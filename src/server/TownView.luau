--!strict
-- Draws a player's town in the world from their save: land, roads, buildings and parked cars,
-- with the web game's own models (Shared.Models). Each town sits on its own lot (Towns.slot);
-- re-rendering only rebuilds what changed.
--
-- Positions follow the web game's grid: tile (x, z) is TILE web units wide, centred so the
-- starter town's middle is the lot's origin, and one web unit is Catalog.SCALE studs.
--
-- Buildings carry attributes the client reads for its job timers: Uid, Def, Level, JobEndsAt
-- (ms, or absent), Owner (user id). Clicking a building (its ClickDetector) taps it, as on the web;
-- another player clicking it is helping out on a visit (onVisit).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local data = require(Game.data) :: any
local placement = require(Game.placement) :: any
local lualib = require(Game.lualib_bundle) :: any
local roadLayout = require(Game.scene_traffic_layout) :: any
local FlatPaint = require(Shared:WaitForChild("FlatPaint")) :: any
local streetFurniture = require(Game.streetFurniture) :: any
local merge = require(Game.merge) :: any
local trafficLevel = require(Game.traffic) :: any
local cityLook = require(Game.cityLook) :: any
local Builder = require(Shared.Models.Builder)
local Pictures = require(Shared.Pictures)
local CityTint = require(Shared.CityTint)
local TownFinish = require(Shared.TownFinish)
local NeonTown = require(Shared.NeonTown) :: any
local Catalog = require(Shared.Models.Catalog)
local Paint = require(Shared.Models.Paint)
local Mods = require(Shared.Models.Mods)
local Panels = require(Shared.Models.Panels)
local Trim = require(Shared.Models.Trim)
local Skins = require(Shared.Models.Skins)
local Ladders = require(Shared.Models.Ladders)
local Grand = require(Shared.Models.Grand)
local TownLink = require(Shared.TownLink)
local RoadLook = require(Shared.RoadLook)
local RoadDetail = require(Shared.RoadDetail)
local StreetLamps = require(Shared.StreetLamps)
local TownNeeds = require(Shared.TownNeeds)

local SCALE = Catalog.SCALE
local TILE = data.TILE * SCALE -- studs per tile
local GRID = data.GRID
local PLOT = data.PLOT

-- Asphalt and lawn in the web game's colours (textures.ts asphaltTex; season.ts grass). The
-- asphalt is every road's (shared/RoadLook), so the town's streets run on into the world's.
local ASPHALT = Color3.fromHex(RoadLook.HEX)
local GRIME = Color3.fromHex("#5f646b")
local PAVING = Color3.fromHex("#eadfc8")
local GRASS = Color3.fromHex(Catalog.GRASS)
-- Ground layers, in studs. The web game stacks its flat layers a few hundredths of a unit apart,
-- which an orthographic camera tells apart; Roblox's camera stands hundreds of studs back, where
-- surfaces that close blend into one (the roads and lots vanished into the grass). So the lawn
-- sits well under the asphalt (top 0.2), and the meadow well under it.
--
-- A textured surface must never lie under a road or a lot, however far down: from afar Roblox
-- draws a Texture over whatever stands just above it, and the lawn's showed through the roads and
-- lots of every plot bought after the first. So the lawn's turf covers only the free tiles, the
-- meadow only the plots not bought, and under roads and lots lies plain untextured ground (BASE).
local LAND_TOP = -0.4
local MEADOW_TOP = -0.9
-- The plain ground on each plot the town owns lies well under all of that (1.5 studs under the
-- turf): from the towns round a player's own, half a stud under the turf flickered through it.
-- The turf, asphalt and lots reach down to it, so no gap shows at their edges.
local LAND_BASE = MEADOW_TOP - 1
local MEADOW = Color3.fromHex(Catalog.MEADOW)
-- The meadow reaches 2,000 studs out from the town's middle; the plots span PLOT_LO to PLOT_HI.
local MEADOW_REACH = 2000
local PLOT_LO = data.PLOT_MIN * PLOT * TILE - (GRID / 2) * TILE
local PLOT_HI = (data.PLOT_MAX + 1) * PLOT * TILE - (GRID / 2) * TILE

-- Lays one of the web game's ground textures (Catalog.TEXTURES: the lawn's or the meadow's) over a
-- part's top face, once its image is uploaded; until then the part's flat colour shows. Images tile
-- from `from` (a world point), so neighbouring parts line up.
local function groundTexture(p: BasePart, key: string, from: Vector3)
	local t = ((Catalog :: any).TEXTURES or {})[key]
	if not t or t.image == 0 then
		return
	end
	local tex = Instance.new("Texture")
	tex.Name = "Ground"
	tex.Face = Enum.NormalId.Top
	Pictures.set(tex, "Texture", t.image)
	tex.StudsPerTileU = t.span
	tex.StudsPerTileV = t.span
	local corner = p.CFrame.Position - p.Size / 2
	tex.OffsetStudsU = (corner.X - from.X) % t.span
	tex.OffsetStudsV = (corner.Z - from.Z) % t.span
	-- Which image it is, for the preview tools (tools/emulate/render.mjs).
	tex:SetAttribute("Image", t.name)
	tex.Parent = p
end

-- A piece of meadow, its top at MEADOW_TOP, centred `at` (studs from the town's middle) and `size`
-- across.
local function meadowPart(parent: Instance, origin: Vector3, at: Vector3, size: Vector3): Part
	local meadow = Instance.new("Part")
	meadow.Name = "Meadow"
	meadow.Anchored = true
	meadow.Size = Vector3.new(size.X, 4, size.Z)
	meadow.CFrame = CFrame.new(origin + Vector3.new(at.X, MEADOW_TOP - 2, at.Z))
	meadow.Color = MEADOW
	-- Flat colour like the web's ground: Roblox's Grass material reads far brighter and greener.
	meadow.Material = Enum.Material.SmoothPlastic
	meadow.TopSurface = Enum.SurfaceType.Smooth
	meadow.CastShadow = false
	-- The web lines its meadow images up 8 units off the town's middle (World.tsx OUTER).
	groundTexture(meadow, "meadow", origin + Vector3.new(8, 0, 8) * SCALE)
	meadow.Parent = parent
	return meadow
end

local TownView = {}
TownView.__index = TownView
-- On in the shared world (server/World), which has its own ground round every town: each town then
-- skips the meadow round its land (it would overlap its neighbours'), keeping only the meadow on
-- its own plots not bought yet.
TownView.sharedGround = false

export type TownView = typeof(setmetatable(
	{} :: {
		folder: Folder,
		origin: Vector3,
		lights: any, -- the save's street lights (Menu > Town), as last drawn
		userId: number,
		onTap: (uid: string) -> (),
		onVisit: ((player: Player, uid: string) -> ())?,
		land: { [string]: Instance },
		landKeys: { [string]: string },
		roads: { [string]: Model },
		lawnKey: string?,
		buildings: { [string]: { model: Model, key: string } },
		cars: { [string]: { model: Model, key: string } },
		-- Each building's far copy (TownView._farCopy), by uid.
		far: { [string]: { BasePart } },
		-- The last save drawn, and the cars whose mod meshes are loading.
		last: any,
		waiting: { [string]: boolean },
	},
	TownView
))

-- World position (studs, ground level) of a tile's centre; x and z may be fractional.
function TownView.tileToWorld(self: TownView, x: number, z: number): Vector3
	return self.origin + Vector3.new((x - (GRID - 1) / 2) * TILE, 0, (z - (GRID - 1) / 2) * TILE)
end

-- The tile under a world position.
function TownView.worldToTile(self: TownView, p: Vector3): (number, number)
	local d = p - self.origin
	return math.round(d.X / TILE + (GRID - 1) / 2), math.round(d.Z / TILE + (GRID - 1) / 2)
end

function TownView.new(parent: Instance, name: string, origin: Vector3, userId: number, onTap: (uid: string) -> (), onVisit: ((player: Player, uid: string) -> ())?): TownView
	local folder = Instance.new("Folder")
	folder.Name = name
	folder:SetAttribute("Owner", userId)
	folder:SetAttribute("Origin", origin)
	folder:SetAttribute("TileSize", TILE)
	folder:SetAttribute("Grid", GRID)
	for _, sub in { "Land", "Lawn", "Roads", "Buildings", "Cars" } do
		local f = Instance.new("Folder")
		f.Name = sub
		f.Parent = folder
	end
	-- Meadow round the town out to the countryside's edge, 4,000 studs across like the web game's
	-- outer ground (World.tsx OUTER), in eight pieces round the plots (a part is at most 2,048
	-- studs); each plot not bought gets its own piece (_renderLand). The far pieces' middles are
	-- past what instance streaming sends a player, so the model is kept persistent: without it
	-- players saw Workspace.Ground in its place.
	local meadows = Instance.new("Model")
	meadows.Name = "Meadow"
	meadows.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	meadows.Parent = folder
	local cuts = { -MEADOW_REACH, PLOT_LO, PLOT_HI, MEADOW_REACH }
	for i = 1, 3 do
		for j = 1, 3 do
			-- (The shared world, server/World, has its own ground round every town.)
			if (i == 2 and j == 2) or TownView.sharedGround then
				continue
			end
			local x0, x1, z0, z1 = cuts[i], cuts[i + 1], cuts[j], cuts[j + 1]
			meadowPart(meadows, origin, Vector3.new((x0 + x1) / 2, 0, (z0 + z1) / 2), Vector3.new(x1 - x0, 0, z1 - z0))
		end
	end
	-- Each building's far copy (TownView._farCopy): its biggest pieces, persistent, so a town is
	-- seen from across the world before its real buildings stream in (client/TownFar hides each
	-- copy while its building is there).
	local far = Instance.new("Model")
	far.Name = "Far"
	far.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	far.Parent = folder
	folder.Parent = parent
	return setmetatable({
		folder = folder,
		origin = origin,
		userId = userId,
		onTap = onTap,
		onVisit = onVisit,
		land = {},
		landKeys = {},
		roads = {},
		buildings = {},
		cars = {},
		far = {},
		last = nil,
		waiting = {},
	}, TownView)
end

function TownView.destroy(self: TownView)
	self.folder:Destroy()
end

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	-- Nothing in the game listens for touches, so Roblox needn't track them on a town's parts.
	p.CanTouch = false
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function splitKey(k: string): (number, number)
	local a, b = string.match(k, "^(-?%d+),(-?%d+)$")
	return tonumber(a) :: number, tonumber(b) :: number
end

-- A building's centre, as World.tsx's centerOf: the middle of its lot.
local function lotSize(def: any, rot: number?): (number, number)
	if (rot or 0) % 2 == 1 then
		return def.h, def.w
	end
	return def.w, def.h
end

-- Land plots: on every plot the town owns, plain ground in the lawn's colour, at the meadow's
-- level (the lawn's textured turf lies over its free tiles: _renderLawn); on every other plot, meadow,
-- less the tiles of the lane out to the world's roads (shared/TownLink) crossing it: no Texture may
-- lie under a road.
function TownView._renderLand(self: TownView, land: { string }, lane: { string }?)
	local owned = {}
	for _, k in land do
		owned[k] = true
	end
	local paved: { [string]: { string } } = {}
	for _, t in lane or {} do
		local x, z = splitKey(t)
		local k = `{x // PLOT},{z // PLOT}`
		paved[k] = paved[k] or {}
		table.insert(paved[k], t)
	end
	for px = data.PLOT_MIN, data.PLOT_MAX do
		for pz = data.PLOT_MIN, data.PLOT_MAX do
			local k = `{px},{pz}`
			local want = if owned[k] then "own" else "meadow:" .. table.concat(paved[k] or {}, ";")
			local have = self.land[k]
			if have and self.landKeys[k] == want then
				continue
			end
			if have then
				have:Destroy()
				self.land[k] = nil
			end
			self.landKeys[k] = want
			local c = self:tileToWorld(px * PLOT + (PLOT - 1) / 2, pz * PLOT + (PLOT - 1) / 2)
			if owned[k] then
				self.land[k] = part({
					Name = k,
					Size = Vector3.new(PLOT * TILE, 4, PLOT * TILE),
					CFrame = CFrame.new(c + Vector3.new(0, LAND_BASE - 2, 0)),
					Color = GRASS,
					Material = Enum.Material.SmoothPlastic,
					CastShadow = false,
					Parent = (self.folder :: any).Land,
				})
			elseif self.folder:FindFirstChild("Meadow") and not paved[k] then
				self.land[k] = meadowPart((self.folder :: any).Meadow, self.origin, c - self.origin, Vector3.new(PLOT * TILE, 0, PLOT * TILE))
			elseif self.folder:FindFirstChild("Meadow") then
				-- Meadow in rows of tiles round the lane, and plain ground under it.
				local m = Instance.new("Model")
				m.Name = `Cut{k}`
				local cut: { [string]: boolean } = {}
				for _, t in paved[k] do
					cut[t] = true
				end
				local done: { [string]: boolean } = {}
				for z = pz * PLOT, pz * PLOT + PLOT - 1 do
					local x = px * PLOT
					while x < (px + 1) * PLOT do
						if cut[`{x},{z}`] or done[`{x},{z}`] then
							x += 1
							continue
						end
						local x1 = x
						while x1 + 1 < (px + 1) * PLOT and not cut[`{x1 + 1},{z}`] do
							x1 += 1
						end
						local z1 = z
						while z1 + 1 < (pz + 1) * PLOT do
							local row = true
							for i = x, x1 do
								if cut[`{i},{z1 + 1}`] or done[`{i},{z1 + 1}`] then
									row = false
									break
								end
							end
							if not row then
								break
							end
							z1 += 1
						end
						for i = x, x1 do
							for j = z, z1 do
								done[`{i},{j}`] = true
							end
						end
						local mid = self:tileToWorld((x + x1) / 2, (z + z1) / 2)
						meadowPart(m, self.origin, mid - self.origin, Vector3.new((x1 - x + 1) * TILE, 0, (z1 - z + 1) * TILE))
						x = x1 + 1
					end
				end
				for _, t in paved[k] do
					local tx, tz = splitKey(t)
					part({
						Name = "Under",
						Size = Vector3.new(TILE, 4, TILE),
						CFrame = CFrame.new(self:tileToWorld(tx, tz) + Vector3.new(0, MEADOW_TOP - 2, 0)),
						Color = MEADOW,
						Material = Enum.Material.SmoothPlastic,
						CastShadow = false,
						Parent = m,
					})
				end
				m.Parent = (self.folder :: any).Meadow
				self.land[k] = m
			end
		end
	end
end

-- Tufts.tsx's small deterministic hash, so the lawn stays put between loads: 0 <= h < 1.
local function imul(a: number, b: number): number
	-- 32-bit multiply, low bits only, without losing precision in doubles.
	local lo = (a * (b % 65536)) % 4294967296
	local hi = ((a * (b // 65536)) % 65536) * 65536
	return (lo + hi) % 4294967296
end
local function hash(x: number, z: number, k: number): number
	local h = (x * 374761393 + z * 668265263 + k * 2147483647) % 4294967296
	h = imul(bit32.bxor(h, bit32.rshift(h, 13)), 1274126177)
	return bit32.bxor(h, bit32.rshift(h, 16)) / 4294967296
end

-- A lawn piece, scaled (s across, s * sy tall) and turned ry about its foot.
local function scatter(parent: Instance, name: string, at: Vector3, ry: number, s: number, sy: number)
	local piece = Builder.build(name)
	if not piece then
		return
	end
	for _, p in piece:GetDescendants() do
		if not p:IsA("MeshPart") and p:GetAttribute("Mesh") and not Builder.previewMeshes then
			-- Its shape isn't uploaded yet, and a field of grey boxes is worse than bare lawn.
			piece:Destroy()
			return
		end
	end
	for _, p in piece:GetDescendants() do
		if p:IsA("BasePart") then
			local cf = p.CFrame
			p.Size = p.Size * Vector3.new(s, s * sy, s)
			p.CFrame = CFrame.new(cf.X * s, cf.Y * s * sy, cf.Z * s) * cf.Rotation
			p.CastShadow = false
			p.CanQuery = false
			p.CanTouch = false
		end
	end
	piece:PivotTo(CFrame.new(at) * CFrame.Angles(0, ry, 0))
	piece.Parent = parent
end

-- Lawn detail on the empty tiles of the town's land, as Tufts.tsx: grass clumps in the season's
-- greens, leaf heaps and mushroom rings in the fall, and pebbles, as many as the web draws. The
-- wildflower drifts of spring and summer are only listed (the Lawn folder's "Blooms"), for each
-- player's screen to draw in those seasons (client/SeasonLook).
local GREENS = 0
for name in Catalog.MODELS do
	if string.match(name, "^tuft:%d+$") then
		GREENS += 1
	end
end
function TownView._renderLawn(self: TownView, land: { string }, roads: { string }, buildings: { any })
	-- Tiles taken by a road or a building, and those of them that are paved (a road, or a lot).
	local used: { [string]: boolean } = {}
	local paved: { [string]: boolean } = {}
	for _, k in roads do
		used[k] = true
		paved[k] = true
	end
	local lots = {}
	for _, b in buildings do
		if b.stored then
			continue
		end
		local def = data.buildingDef(b.def)
		local w, h = lotSize(def, b.rot)
		local lot = def.kind ~= "decor" and def.kind ~= "obstacle"
		table.insert(lots, `{b.x},{b.z},{w},{h}`)
		for i = 0, w - 1 do
			for j = 0, h - 1 do
				used[`{b.x + i},{b.z + j}`] = true
				if lot then
					paved[`{b.x + i},{b.z + j}`] = true
				end
			end
		end
	end
	local key = table.concat(land, ";") .. "|" .. table.concat(roads, ";") .. "|" .. table.concat(lots, ";")
	if key == self.lawnKey then
		return
	end
	self.lawnKey = key
	local folder = (self.folder :: any).Lawn :: Folder
	-- The old lawn goes only once the new one is down, so no player's screen ever catches the bare
	-- land under it between the two (it flashed green through the winter snow on every placement).
	local old = folder:GetChildren()
	-- The lawn's turf, textured, over every tile that isn't paved: each plot's free tiles in as few
	-- rectangles as rows allow. Never under a road or lot (see LAND_TOP).
	local corner = self:tileToWorld(-0.5, -0.5)
	for _, k in land do
		local px, pz = splitKey(k)
		local done: { [string]: boolean } = {}
		local function free(x: number, z: number): boolean
			local t = `{x},{z}`
			return not paved[t] and not done[t]
		end
		for z = pz * PLOT, pz * PLOT + PLOT - 1 do
			for x = px * PLOT, px * PLOT + PLOT - 1 do
				if not free(x, z) then
					continue
				end
				local x1 = x
				while x1 + 1 < (px + 1) * PLOT and free(x1 + 1, z) do
					x1 += 1
				end
				local z1 = z
				while z1 + 1 < (pz + 1) * PLOT do
					local row = true
					for i = x, x1 do
						if not free(i, z1 + 1) then
							row = false
							break
						end
					end
					if not row then
						break
					end
					z1 += 1
				end
				for i = x, x1 do
					for j = z, z1 do
						done[`{i},{j}`] = true
					end
				end
				local turf = part({
					Name = "Turf",
					Size = Vector3.new((x1 - x + 1) * TILE, LAND_TOP - LAND_BASE, (z1 - z + 1) * TILE),
					CFrame = CFrame.new(self:tileToWorld((x + x1) / 2, (z + z1) / 2) + Vector3.new(0, (LAND_TOP + LAND_BASE) / 2, 0)),
					Color = GRASS,
					Material = Enum.Material.SmoothPlastic,
					CastShadow = false,
					Parent = folder,
				})
				groundTexture(turf, "grass", corner)
			end
		end
	end
	local fall = Catalog.SEASON == "fall"
	local winter = Catalog.SEASON == "winter"
	local blooms = {}
	for _, k in land do
		local px, pz = splitKey(k)
		for x = px * PLOT, px * PLOT + PLOT - 1 do
			for z = pz * PLOT, pz * PLOT + PLOT - 1 do
				if used[`{x},{z}`] then
					continue
				end
				local c = self:tileToWorld(x, z) + Vector3.new(0, LAND_TOP, 0)
				local function spot(k2: number, spread: number): Vector3
					return c + Vector3.new((hash(x, z, k2) - 0.5) * TILE * spread, 0, (hash(x, z, k2 + 101) - 0.5) * TILE * spread)
				end
				-- Far fewer clumps than the web's 3 to 5 a tile: every town's lawn reaches every
				-- player, and thousands of little parts cost phones and slow PCs their frame rate
				-- and their load time. One clump on about a third of the tiles, a little bigger,
				-- over the grass picture still reads as a lawn.
				local tufts = if hash(x, z, 0) < (if winter then 0.15 else 0.35) then 1 else 0
				if GREENS > 0 then
					for t = 0, tufts - 1 do
						local tint = ((x + z + t) % GREENS + GREENS) % GREENS + 1
						scatter(folder, `tuft:{tint}`, spot(t + 1, 0.85), hash(x, z, t + 30) * 6, 1.3 + hash(x, z, t + 40) * 0.6, 0.7 + hash(x, z, t + 50) * 0.6)
					end
				end
				local roll = hash(x, z, 7)
				if (fall or winter) and roll > 0.95 then
					scatter(folder, "heap", spot(11, 0.6), hash(x, z, 12) * 6, 0.6 + hash(x, z, 13) * 0.5, 1)
				end
				if fall and roll > 0.5 and roll < 0.515 then
					local mid = spot(14, 0.4)
					for i = 0, 5 do
						local a = i / 6 * math.pi * 2
						scatter(folder, "mushroom", mid + Vector3.new(math.cos(a), 0, math.sin(a)) * 0.3 * SCALE, a, 0.7 + hash(x, z, i + 90) * 0.5, 1)
					end
				end
				if roll < 0.08 then
					-- A drift of six wildflowers, which only grows in spring and summer: each one's foot,
					-- turn, size and which of the season's colours, for the players' screens to draw then
					-- (client/SeasonLook), so the other half of the year costs nothing.
					local mid = spot(9, 0.5)
					local tint = math.floor(hash(x, z, 8) * 4)
					for f = 0, 5 do
						local at = mid + Vector3.new((hash(x, z, f + 60) - 0.5) * 0.7 * SCALE, 0, (hash(x, z, f + 70) - 0.5) * 0.7 * SCALE)
						table.insert(blooms, string.format("%.2f,%.2f,%.2f,%d,%.3f,%d", at.X, at.Y, at.Z, f, 0.7 + hash(x, z, f + 80) * 0.4, tint))
					end
				end
				if hash(x, z, 15) < 0.06 then
					scatter(folder, `rock:{(x + z) % 3 + 1}`, spot(16, 0.85), hash(x, z, 17) * 6, 0.22 + hash(x, z, 18) * 0.2, 1)
				end
			end
		end
	end
	folder:SetAttribute("Blooms", table.concat(blooms, ";"))
	for _, o in old do
		o:Destroy()
	end
end

-- Road tiles, put together the way World.tsx's RoadTile does: asphalt, a sidewalk on every side
-- without road next door (rounding off corners, with ramps where crosswalks land), lane paint,
-- crosswalks and stop lines by intersections, manholes, and the lamps, hydrants and furniture
-- streetFurniture.ts stands on the sidewalks. The pieces themselves are the web game's own models.
local SIDES = { "e", "w", "s", "n" }
local SIDE_INDEX = { e = 1, w = 2, s = 3, n = 4 }
local SIDE_ROT = { s = 0, n = math.pi, e = math.pi / 2, w = -math.pi / 2 }
-- The sides at the -x and +x ends of a side's own frame (Roadside.tsx ENDS).
local ENDS = { s = { "w", "e" }, e = { "s", "n" }, w = { "n", "s" }, n = { "e", "w" } }
local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
-- A tile's corners in CornerCurb turn order: east/west arm, south/north arm, diagonal step.
local CORNERS = { { 1, 3, 1, 1 }, { 1, 4, 1, -1 }, { 2, 4, -1, -1 }, { 2, 3, -1, 1 } }
local HALF = data.TILE / 2 -- web units, as the pieces are measured
local WALK = 0.4
-- Lane paint and kerb grime sit clearly above the asphalt (half a stud), for the same reason as
-- LAND_TOP; client/FlatPaint sinks them flush with it round a player on the street.
local PAINT_UP = 0.5
local PAINT_Y = 0.02 * SCALE + PAINT_UP

-- A flat strip of paint lying on the asphalt, at (x, z) web units from the tile's middle.
local function paint(m: Model, c: Vector3, x: number, z: number, w: number, d: number, color: string)
	local p = part({
		Name = "Paint",
		Size = Vector3.new(w * SCALE, 0.1, d * SCALE),
		CFrame = CFrame.new(c + Vector3.new(x * SCALE, PAINT_Y - 0.05, z * SCALE)),
		Color = Color3.fromHex(color),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = m,
	})
	FlatPaint.mark(p, PAINT_UP)
end

-- The web's sidewalk pieces stand on y = 0 and the asphalt's top is 0.2 over it, so as they come
-- their sides share a plane with the asphalt's edge for that 0.2 (the herringbone flickered with
-- grey along every sidewalk's outer side), and the paving runs 0.04 inside the kerb with its top
-- 0.1 under the kerb's (flicker along the kerb's road face and top). So, before a sidewalk, corner
-- or fillet piece is placed: everything in it starts at the asphalt's top, and the paving starts
-- where the kerb ends, side by side with it, not inside it.
local TACTILE = Color3.fromHex("#e8b730")
local ROADSIDE = { walk = true, curb = true, fillet = true }
local function settleRoadside(piece: Model)
	local top = 0.02 * SCALE
	local pivot = piece:GetPivot()
	local kerbs, slabs = {}, {}
	for _, p in piece:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		local cf = pivot:ToObjectSpace(p.CFrame)
		if math.abs(cf.UpVector.Y) < 0.999 then
			continue
		end
		local lo, hi = cf.Y - p.Size.Y / 2, cf.Y + p.Size.Y / 2
		if lo < top - 0.001 and hi > top + 0.3 then
			p.Size = Vector3.new(p.Size.X, hi - top, p.Size.Z)
			cf = cf + Vector3.new(0, (top + hi) / 2 - cf.Y, 0)
			p.CFrame = pivot * cf
		end
		-- The yellow bumps where a crossing's ramp comes down: a thin mat, not a plank.
		if p.Color == TACTILE and p.Size.Y < 0.5 then
			FlatPaint.mark(p, 0.3, 0.06)
		end
		if p:IsA("Part") then
			-- World-axis extents in the piece's frame (the pieces turn in quarter turns).
			local ex = math.abs(cf.RightVector.X) * p.Size.X + math.abs(cf.LookVector.X) * p.Size.Z
			local ez = math.abs(cf.RightVector.Z) * p.Size.X + math.abs(cf.LookVector.Z) * p.Size.Z
			local box = { p = p, cf = cf, x = cf.X, z = cf.Z, ex = ex, ez = ez }
			if p.Material == Enum.Material.Pavement then
				table.insert(slabs, box)
			elseif math.min(ex, ez) < 1 and p.Size.Y > 0.5 then
				table.insert(kerbs, box)
			end
		end
	end
	for _, s in slabs do
		-- Across the sidewalk is the slab's short way; the kerb lies on the side toward the road.
		local acrossX = s.ex < s.ez
		local c, e = if acrossX then s.x else s.z, if acrossX then s.ex else s.ez
		local outer = c + math.sign(c) * e / 2
		local inner = c - math.sign(c) * e / 2
		for _, k in kerbs do
			local kc, ke = if acrossX then k.x else k.z, if acrossX then k.ex else k.ez
			local kOuter = kc + math.sign(c) * ke / 2
			if math.sign(kc) == math.sign(c) and math.abs(kOuter) > math.abs(inner) and math.abs(kOuter) < math.abs(outer) then
				inner = kOuter
			end
		end
		local width = math.abs(outer - inner)
		if width < e - 0.001 then
			local mid = (outer + inner) / 2
			local cf = s.cf + (if acrossX then Vector3.new(mid - s.x, 0, 0) else Vector3.new(0, 0, mid - s.z))
			-- The slab's own axis that lies across the sidewalk.
			local alongRight = if acrossX then math.abs(cf.RightVector.X) > 0.5 else math.abs(cf.RightVector.Z) > 0.5
			s.p.Size = if alongRight then Vector3.new(width, s.p.Size.Y, s.p.Size.Z) else Vector3.new(s.p.Size.X, s.p.Size.Y, width)
			s.p.CFrame = pivot * cf
		end
	end
end

local function place(m: Model, name: string, cf: CFrame)
	local piece = Builder.build(name)
	if piece then
		if ROADSIDE[string.match(name, "^[^:]+")] then
			settleRoadside(piece)
		end
		piece:PivotTo(cf)
		for _, d in piece:GetChildren() do
			d.Parent = m
		end
		piece:Destroy()
	end
end

-- Stands a street lamp (shared/StreetLamps) on a road tile, in the town's own post and light
-- colour. street: what kind of road it's on, for the Mixed look ("avenue", "junction", "x", "z").
function TownView._standLamp(self: TownView, m: Instance, at: CFrame, street: string)
	local hex, post = StreetLamps.look(self.lights)
	local lamp = StreetLamps.build(StreetLamps.kindFor(post, street == "avenue", street == "junction", street == "x"), hex)
	lamp:SetAttribute("Street", street)
	lamp:PivotTo(at)
	lamp.Parent = m
end

-- The lamps already standing take on newly picked lights: a new colour in place, a new post swapped
-- in on the same spot (the road tiles themselves aren't built again).
function TownView._renderLights(self: TownView, lights: any)
	local hex, post = StreetLamps.look(lights)
	local was, wasPost = StreetLamps.look(self.lights)
	self.lights = lights
	if hex == was and post == wasPost then
		return
	end
	for _, road in self.roads do
		for _, lamp in road:GetChildren() do
			local street = lamp:GetAttribute("Street")
			if lamp.Name ~= "StreetLamp" or type(street) ~= "string" then
				continue
			end
			if StreetLamps.kindFor(post, street == "avenue", street == "junction", street == "x") == lamp:GetAttribute("Kind") then
				StreetLamps.tint(lamp, hex)
			else
				local at = (lamp :: Model):GetPivot()
				lamp:Destroy()
				self:_standLamp(road, at, street)
			end
		end
	end
end

function TownView._roadModel(self: TownView, t: any): Model
	local m = Instance.new("Model")
	m.Name = t.key
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local c = self:tileToWorld(t.x, t.z)
	local here = CFrame.new(c)
	local arms, xing = t.arms, t.xing
	local e, w, s, n = arms[1], arms[2], arms[3], arms[4]
	local straightX = not t.junction and (e or w) and not s and not n
	local straightZ = not t.junction and (s or n) and not e and not w
	local crossing = xing[1] or xing[2] or xing[3] or xing[4]
	local plain = (straightX or straightZ) and not crossing
	local avenue = t.oneWay >= 0
	-- Asphalt, its top just above the grass (LAYER.lot).
	part({
		Name = "Asphalt",
		Size = Vector3.new(TILE, 0.02 * SCALE - LAND_BASE, TILE),
		CFrame = CFrame.new(c + Vector3.new(0, (0.02 * SCALE + LAND_BASE) / 2, 0)),
		Color = ASPHALT,
		Material = (Enum.Material :: any)[RoadLook.MATERIAL],
		CastShadow = false,
		Parent = m,
	})
	local drains = {}
	for i, sd in SIDES do
		if arms[i] then
			continue
		end
		-- What the sidewalk meets at each end: a corner, a crosswalk ramp, or more sidewalk.
		local ends = {}
		for k, other in ENDS[sd] do
			local j = SIDE_INDEX[other]
			ends[k] = if not arms[j] then "corner" elseif xing[j] then "ramp" else "open"
		end
		local drain = plain and (t.x * 2 + t.z + (i - 1)) % 4 == 0
		drains[i] = drain and ends[1] == "open" and ends[2] == "open"
		place(m, `walk:{sd}:{ends[1]}:{ends[2]}` .. (if drains[i] then ":drain" else ""), here)
		-- Grime along the kerb (RoadWear). It stops short of a corner's sidewalk and of the stop
		-- line and zebra at a crossing, rather than lying 0.025 over their paint (it flickered).
		local rot = CFrame.Angles(0, SIDE_ROT[sd], 0)
		local function reach(e: string): number
			return if e == "corner" then (HALF - WALK) * SCALE - 0.04 elseif e == "ramp" then (HALF - 0.62) * SCALE else HALF * SCALE
		end
		local a0, a1 = -reach(ends[1]), reach(ends[2])
		local grime = part({
			Name = "Grime",
			Size = Vector3.new(a1 - a0, 0.05, 0.32 * SCALE),
			CFrame = here * rot * CFrame.new((a0 + a1) / 2, PAINT_Y, (HALF - WALK - 0.16) * SCALE),
			Color = GRIME,
			Transparency = 0.55,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = m,
		})
		-- (Lower than the paint, up close.)
		FlatPaint.mark(grime, PAINT_UP + 0.025, 0.02)
	end
	for i, corner in t.corners do
		if corner then
			place(m, `{corner}:{i - 1}`, here)
		end
	end
	local manhole = plain and (t.x * 3 + t.z * 7) % 5 == 1
	-- (For the wear and fittings each player's screen adds: client/TownDetail.)
	-- (Its look, the last of the words, is ageRoads'.)
	m:SetAttribute("Tile", RoadDetail.write({ look = 2, seed = 0, x = t.x, z = t.z, arms = arms, xing = xing, oneWay = t.oneWay, drains = drains, manhole = manhole }))
	if manhole then
		place(m, "manhole", here * CFrame.new((if straightX then 0 else 0.45) * SCALE, 0, (if straightX then 0.45 else 0) * SCALE))
	end
	-- Zebra crossings where the road meets an intersection, and stop lines before them.
	for i, sd in SIDES do
		if not xing[i] then
			continue
		end
		local across = sd == "e" or sd == "w"
		local off = (if sd == "e" or sd == "s" then 1 else -1) * (HALF - 0.32)
		for _, o in { -0.45, -0.15, 0.15, 0.45 } do
			if across then
				paint(m, c, off, o, 0.34, 0.16, "#f5f5f5")
			else
				paint(m, c, o, off, 0.16, 0.34, "#f5f5f5")
			end
		end
		if t.oneWay < 0 or t.oneWay == i - 1 then
			local dx, dz = DIRS[i][1], DIRS[i][2]
			local rx, rz = -dz, dx
			local at = HALF - 0.58
			-- Across the lane from the middle to the kerb, not on into the sidewalk (paint under
			-- the paving flickered through it).
			local o, w = (0.05 + HALF - WALK - 0.01) / 2, HALF - WALK - 0.06
			paint(m, c, dx * at + rx * o, dz * at + rz * o, if dx ~= 0 then 0.08 else w, if dx ~= 0 then w else 0.08, "#fafafa")
		end
	end
	local function dashes(alongX: boolean)
		for k, o in { -0.5, 0.5 } do
			local len = 0.45
			-- (Only up to the stop line at a crossing, not on over the zebra.)
			if xing[if alongX then 3 - k else 5 - k] then
				o, len = math.sign(o) * 0.31, 0.22
			end
			if alongX then
				paint(m, c, o, 0, len, 0.07, "#fafafa")
			else
				paint(m, c, 0, o, 0.07, len, "#fafafa")
			end
		end
	end
	if straightX or straightZ then
		dashes(straightX == true)
	end
	if avenue then
		dashes(t.oneWay < 2)
		if t.mate == 0 or t.mate == 2 then
			-- Double yellow line down the middle of the avenue.
			local alongX = t.mate >= 2
			local edge = HALF
			for _, o in { -0.07, 0.07 } do
				if alongX then
					paint(m, c, 0, edge + o, data.TILE, 0.06, "#ffca28")
				else
					paint(m, c, edge + o, 0, 0.06, data.TILE, "#ffca28")
				end
			end
		end
	end
	-- Lamps, hydrants and sidewalk furniture.
	-- (What stands where, for the fine detail each player's screen adds: client/TownDetail.)
	local stands = {}
	for _, f in streetFurniture.furnitureOf(t) do
		local at = here * CFrame.Angles(0, SIDE_ROT[f.side], 0) * CFrame.new(f.x * SCALE, 0, f.z * SCALE)
		if f.kind == "lamp" then
			-- The post and light the player picked (Menu > Town > Street lights).
			local street = if avenue then "avenue" elseif t.junction then "junction" elseif straightX then "x" else "z"
			-- Its foot stands on the pavement, clear of the kerb.
			self:_standLamp(m, at * CFrame.new(0, 0.75, 0.9), street)
		else
			place(m, `prop:{f.kind}`, at)
			table.insert(stands, string.format("%s,%.2f,%.2f,%.2f,%.3f", f.kind, at.X, at.Y, at.Z, SIDE_ROT[f.side]))
		end
	end
	if #stands > 0 then
		m:SetAttribute("Stands", table.concat(stands, ";"))
	end
	return m
end

function TownView._renderRoads(self: TownView, roads: { string }, skip: string?)
	local layout = roadLayout.layoutRoads(roads)
	local all = layout.tiles
	local seen = {}
	all:forEach(function(_, t: any)
		if t.key == skip then
			-- Only there to open the lane's end onto the spur (shared/TownLink).
			return
		end
		-- Zebra crossings where a road meets an intersection.
		local xing = {}
		for i, d in DIRS do
			local nb = all:get(`{t.x + d[1]},{t.z + d[2]}`)
			xing[i] = not t.junction and nb ~= nil and nb.junction == true
		end
		-- Corners (south-east round to south-west): a rounded kerb inside a bend, a rounded
		-- sidewalk on the outside corner of a block where two roads meet.
		local corners = {}
		for i, cn in CORNERS do
			local a, b = t.arms[cn[1]], t.arms[cn[2]]
			corners[i] = if not a and not b then "fillet" elseif a and b and not all:has(`{t.x + cn[3]},{t.z + cn[4]}`) then "curb" else false
		end
		local tile = {
			key = t.key,
			x = t.x,
			z = t.z,
			arms = t.arms,
			junction = t.junction,
			oneWay = t.oneWay,
			mate = t.mate,
			xing = xing,
			corners = corners,
		}
		local key = `{t.key}|{t.junction}|{t.oneWay}|{t.mate}|{tostring(t.arms[1])}{tostring(t.arms[2])}{tostring(t.arms[3])}{tostring(t.arms[4])}|`
			.. `{tostring(xing[1])}{tostring(xing[2])}{tostring(xing[3])}{tostring(xing[4])}|{tostring(corners[1])}{tostring(corners[2])}{tostring(corners[3])}{tostring(corners[4])}`
		seen[key] = true
		if not self.roads[key] then
			local m = self:_roadModel(tile)
			-- Kerbs, sidewalks and paint lie nearly flat: their shadows can't be seen, but every
			-- shadow-casting part is drawn a second time each frame (half a town's were these).
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and d.CastShadow and d.Size.Y < 1.5 then
					d.CastShadow = false
				end
			end
			m.Parent = (self.folder :: any).Roads
			m:SetAttribute("Key", t.key)
			self.roads[key] = m
		end
	end)
	for k, m in self.roads do
		if not seen[k] then
			m:Destroy()
			self.roads[k] = nil
		end
	end
end

-- How worn each stretch of the town's own roads is (server/RoadCare), written in its tile's words for
-- the players' screens (client/TownDetail). The lane out to the world's roads stays as it is.
function TownView.ageRoads(self: TownView)
	local own = self.last and self.last.roads
	local look = if own then (require(script.Parent.RoadCare) :: any).looks(self.userId, own) else nil
	if not look then
		return
	end
	local mine = {}
	for _, k in own do
		mine[k] = true
	end
	for _, m in self.roads do
		local key, words = m:GetAttribute("Key"), m:GetAttribute("Tile")
		if type(key) == "string" and type(words) == "string" and mine[key] then
			local now = RoadDetail.aged(words, look(key))
			if now ~= words then
				m:SetAttribute("Tile", now)
			end
		end
	end
end

-- Grows a model built at the origin by s along its own axes (World.tsx groupScale): evenly for a
-- 2x2 or 4x4 block, along one side for a pair. A stretched part grows by how much the stretch
-- lengthens each of its own axes, so turned pieces stay close to the web's shape.
local function stretch(model: Model, s: Vector3)
	if s.X == s.Y and s.Y == s.Z then
		if s.X ~= 1 then
			model:ScaleTo(s.X)
		end
		return
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local cf = p.CFrame
			local r = cf.Rotation
			p.Size = p.Size * Vector3.new((r.XVector * s).Magnitude, (r.YVector * s).Magnitude, (r.ZVector * s).Magnitude)
			p.CFrame = CFrame.new(cf.Position * s) * r
		end
	end
end

-- The model a building (or a merged block, `g`) draws, built at the origin and turned to face its
-- road. A merged block is the top-left building's model grown to fill it (a 2x4 is two 2x2s side
-- by side); four level 10 houses are the Vanguard Tower, eight the Globe Tower (World.tsx
-- BuildingLot), when the model build has them.
-- Each building's grown levels (server/Levels/<id>, from tools/models), loaded the first time a
-- town has that building.
local levelsDir = script.Parent:FindFirstChild("Levels")
local levelsIn: { [string]: boolean } = {}
local function withLevels(id: string)
	if levelsIn[id] then
		return
	end
	levelsIn[id] = true
	local m = levelsDir and levelsDir:FindFirstChild(id)
	if m and m:IsA("ModuleScript") then
		Builder.addModels(require(m) :: any)
	end
end
TownView.withLevels = withLevels

-- Puts what this save's town is drawn with ahead of the rest of a new server's 3D shapes. Returns
-- whether it's all in (Builder.fetchFirst).
function TownView.fetchFirst(save: any): () -> boolean
	for _, b in save.buildings or {} do
		withLevels(b.def)
	end
	return Builder.fetchFirst(TownNeeds.names(save, data.buildingLevel))
end

-- Puts one copy of a model in with the others of its block. Their parked cars are numbered from one
-- in each copy (tools/models/parked.mjs): this copy's go on from the rest.
local function join(model: Model, m: Model)
	local most = 0
	for _, d in model:GetChildren() do
		most = math.max(most, (d:GetAttribute("Vehicle") :: number?) or 0)
	end
	for _, d in m:GetChildren() do
		local n = d:GetAttribute("Vehicle") :: number?
		if n then
			d:SetAttribute("Vehicle", n + most)
		end
		d.Parent = model
	end
	m:Destroy()
end

local function blockModel(b: any, g: any, turn: number, level: number): Model?
	withLevels(b.def)
	local name = Builder.buildingName(b.def, level) or Builder.buildingName("parked", 1)
	local facing = CFrame.Angles(0, turn * math.pi / 2, 0)
	if g and merge.isGlobe(g) and Builder.has("landmark:globe") then
		local m = Builder.build("landmark:globe") :: Model
		m:PivotTo(facing)
		return m
	end
	if g and merge.isLandmark(g) and Builder.has("landmark:vanguard") then
		local m = Builder.build("landmark:vanguard") :: Model
		stretch(m, Vector3.one * (math.min(g.cols, g.rows) / 2))
		m:PivotTo(facing)
		return m
	end
	if not name then
		return nil
	end
	if not g then
		local m = Builder.build(name)
		if m then
			Ladders.add(m, name)
			m:PivotTo(facing)
		end
		return m
	end
	-- A merged home or shop gets its own bigger design at people scale (shared/Models/Grand), and a
	-- merged park is its own model laid out again at true size, rather than one grown 2x or 4x.
	local def = data.buildingDef(b.def)
	local lw = (if turn % 2 == 0 then g.w else g.h) * TILE
	local ld = (if turn % 2 == 0 then g.h else g.w) * TILE
	if g.cols * g.rows >= 4 then
		-- (Keeping its type: a Sky Tower stays a tower, a house a house; by its name at this level
		-- and one building's height.)
		local grand = Grand.build(def, level, lw, ld, data.levelName(def, level), Grand.height(Catalog.MODELS[name]))
		if grand then
			grand:PivotTo(facing)
			return grand
		end
		if Grand.PARKS[def.id] then
			local model: Model? = nil
			for _, at in Grand.tiles(lw, ld, def.w * TILE, def.h * TILE) do
				local m = Builder.build(name)
				if not m then
					return nil
				end
				m:PivotTo(facing * CFrame.new(at))
				if model then
					join(model, m)
				else
					model = m
				end
			end
			if model then
				model.WorldPivot = facing
			end
			return model
		end
	end
	local model: Model? = nil
	for _, part in merge.groupParts(g, turn) do
		-- The model the web draws for this block (a pair laid out longer, props and people kept at
		-- their true size: tools/models), grown by what's left (a 4x4 is the 2x2 grown twice over);
		-- the single building stretched to fit when there's none.
		local sx, sy, sz = part.scale[1], part.scale[2], part.scale[3]
		local k = if sx == sy and sy == sz and sx > 2 then sx / 2 else 1
		local drawn = Builder.buildingName(b.def, level, `{sx / k}x{sy / k}x{sz / k}`)
		local m = Builder.build(drawn or name)
		if not m then
			return nil
		end
		Ladders.add(m, drawn or name)
		stretch(m, if drawn then Vector3.one * k else Vector3.new(sx, sy, sz))
		-- (How many times its usual size it stands: client/TownDetail grows its fine detail with it.)
		if math.min(sx, sy, sz) > 1 then
			m:SetAttribute("Grown", math.min(sx, sy, sz))
		end
		m:PivotTo(CFrame.new(part.at[1] * TILE, 0, part.at[2] * TILE) * facing)
		if model then
			join(model, m)
		else
			model = m
		end
	end
	return model
end

-- Flat layers closer than this (studs) flicker against each other from Roblox's camera (0.25
-- still did from the neighbouring towns).
local LAYER_GAP = 0.5
-- A small one (a court's key, a mat) isn't seen from that far, and half a stud makes a box of it.
local SMALL_LAYER, SMALL_GAP = 6, 0.2

-- How much of a car's length and width its wheels stand within.
local WHEELS_IN = 0.7

-- Stands a parked car, whole, on the highest layer under its wheels: raised layers came up round
-- them (cars, buses and engines sank half a stud into yards and car parks, Studio 2026-12-28), and
-- some of a merged block's cars hung just over theirs.
local function standOn(list: { BasePart }, layers: { any })
	local low, x0, x1, z0, z1 = math.huge, math.huge, -math.huge, math.huge, -math.huge
	for _, p in list do
		local r, size = p.CFrame, p.Size
		local ex = math.abs(r.RightVector.X) * size.X + math.abs(r.UpVector.X) * size.Y + math.abs(r.LookVector.X) * size.Z
		local ey = math.abs(r.RightVector.Y) * size.X + math.abs(r.UpVector.Y) * size.Y + math.abs(r.LookVector.Y) * size.Z
		local ez = math.abs(r.RightVector.Z) * size.X + math.abs(r.UpVector.Z) * size.Y + math.abs(r.LookVector.Z) * size.Z
		low = math.min(low, r.Y - ey / 2)
		x0, x1 = math.min(x0, r.X - ex / 2), math.max(x1, r.X + ex / 2)
		z0, z1 = math.min(z0, r.Z - ez / 2), math.max(z1, r.Z + ez / 2)
	end
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local hx, hz = (x1 - x0) / 2 * WHEELS_IN, (z1 - z0) / 2 * WHEELS_IN
	local top = -math.huge
	for _, o in layers do
		-- (One it stood on, or a little in; not a deck or roof over it.)
		if o.was < low + 0.6 and o.top > top and o.x0 < cx + hx and o.x1 > cx - hx and o.z0 < cz + hz and o.z1 > cz - hz then
			top = o.top
		end
	end
	if top - low > -1 and math.abs(top - low) > 0.01 then
		for _, p in list do
			p.CFrame += Vector3.new(0, top - low, 0)
		end
	end
end

-- The web's models stack flat layers (a yard on a slab, a stripe on a yard) a few hundredths of a
-- unit apart, which flicker in Roblox (Rusty's yard did). Raises the top of each thin flat block or
-- disc lying within LAYER_GAP of a lower layer it overlaps, keeping its underside where it was.
-- `floor` is the top of the paved lot under the model, if any.
local function spreadLayers(model: Model, floor: number?)
	type Layer = { top: number, was: number, low: number, x0: number, x1: number, z0: number, z1: number }
	local layers: { Layer } = {}
	-- The layers raised, for what lies on them (`was`: how high its top came).
	local raised: { any } = {}
	local items = {}
	-- The parked cars, each one's pieces together: they stand on a layer whole, at the end.
	local vehicles: { [number]: { BasePart } } = {}
	for _, p in model:GetDescendants() do
		local vehicle = p:GetAttribute("Vehicle") :: number?
		if vehicle and p:IsA("BasePart") then
			vehicles[vehicle] = vehicles[vehicle] or {}
			table.insert(vehicles[vehicle], p)
			continue
		end
		-- (The Neon theme's glowing lines run round the walls: not layers.)
		if not (p:IsA("Part") or p:IsA("MeshPart")) or NeonTown.isTrim(p) then
			continue
		end
		local r = p.CFrame
		local size = p.Size
		-- Its footprint on the ground, and how tall it stands.
		local ex = math.abs(r.RightVector.X) * size.X + math.abs(r.UpVector.X) * size.Y + math.abs(r.LookVector.X) * size.Z
		local ey = math.abs(r.RightVector.Y) * size.X + math.abs(r.UpVector.Y) * size.Y + math.abs(r.LookVector.Y) * size.Z
		local ez = math.abs(r.RightVector.Z) * size.X + math.abs(r.UpVector.Z) * size.Y + math.abs(r.LookVector.Z) * size.Z
		-- The part's own axis that stands upright, if any.
		local axis: string? = nil
		if not p:IsA("Part") then
			-- (Lettering and curved paint lying on a layer goes up with it, and so does a small ball or
			-- bush the raised layer would bury: a court's ball sank in its floor. Others stay.)
			local round = ey <= 1.2 and math.abs(ex - ey) < 0.12 and math.abs(ez - ey) < 0.12
			if ey > 0.5 and not round then
				continue
			end
		elseif p.Shape == Enum.PartType.Block then
			if math.abs(r.UpVector.Y) > 0.999 then
				axis = "Y"
			elseif math.abs(r.RightVector.Y) > 0.999 then
				axis = "X"
			elseif math.abs(r.LookVector.Y) > 0.999 then
				axis = "Z"
			end
		elseif p.Shape == Enum.PartType.Cylinder and math.abs(r.RightVector.Y) > 0.999 then
			axis = "X"
		end
		if not axis and p:IsA("Part") then
			continue
		end
		local at = r.Position
		table.insert(items, {
			part = p :: BasePart,
			axis = axis,
			-- Thin and wide: a layer that may be raised.
			flat = axis ~= nil and ey <= 1 and math.min(ex, ez) - ey >= 1,
			layer = { top = at.Y + ey / 2, was = at.Y + ey / 2, low = at.Y - ey / 2, x0 = at.X - ex / 2, x1 = at.X + ex / 2, z0 = at.Z - ez / 2, z1 = at.Z + ez / 2 },
		})
	end
	table.sort(items, function(a, b)
		return a.layer.top < b.layer.top
	end)
	if floor then
		table.insert(layers, { top = floor, was = floor, low = floor - 1, x0 = -math.huge, x1 = math.huge, z0 = -math.huge, z1 = math.huge })
	end
	local function over(o: Layer, l: Layer): boolean
		return o.x0 < l.x1 and l.x0 < o.x1 and o.z0 < l.z1 and l.z0 < o.z1
	end
	-- Most of it lies on the other layer: raising that one buries it unless it goes up too.
	local function liesOn(l: Layer, o: Layer): boolean
		local w = math.min(o.x1, l.x1) - math.max(o.x0, l.x0)
		local d = math.min(o.z1, l.z1) - math.max(o.z0, l.z0)
		return w * d > 0.5 * (l.x1 - l.x0) * (l.z1 - l.z0)
	end
	-- Lifts a part's top by `by`, its underside staying put.
	local function grow(p: BasePart, axis: string, by: number)
		local cf = p.CFrame
		p.Size += if axis == "X" then Vector3.new(by, 0, 0) elseif axis == "Y" then Vector3.new(0, by, 0) else Vector3.new(0, 0, by)
		p.CFrame = cf + Vector3.new(0, by / 2, 0)
	end
	-- Pieces of one surface (a rounded field is a slab and two discs: same look, tops level) rise
	-- together, or the surface comes apart in steps.
	local sheetOf: { [any]: { any } } = {}
	for i, it in items do
		if not it.flat then
			continue
		end
		sheetOf[it] = sheetOf[it] or { it }
		for j = i + 1, #items do
			local other = items[j]
			if other.layer.top - it.layer.top > 0.1 then
				break
			end
			local mine, theirs = sheetOf[it], sheetOf[other]
			if other.flat and mine ~= theirs and other.part.Color == it.part.Color and other.part.Material == it.part.Material and over(it.layer, other.layer) then
				for _, o in theirs or { other } do
					table.insert(mine, o)
					sheetOf[o] = mine
				end
			end
		end
	end
	local settled: { [any]: boolean } = {}
	for _, it in items do
		local l = it.layer
		if settled[it] then
			continue
		end
		if it.flat and #sheetOf[it] > 1 then
			local sheet = sheetOf[it]
			local top, gap = l.top, SMALL_GAP
			for _, s in sheet do
				local o = s.layer
				top = math.max(top, o.top)
				if math.min(o.x1 - o.x0, o.z1 - o.z0) >= SMALL_LAYER then
					gap = LAYER_GAP
				end
			end
			local moved = true
			while moved do
				moved = false
				for _, o in layers do
					for _, s in sheet do
						if over(o, s.layer) and (math.abs(top - o.top) < gap - 0.001 or (top < o.top and liesOn(s.layer, o))) then
							top = o.top + gap
							moved = true
						end
					end
				end
			end
			for _, s in sheet do
				local o = s.layer
				if top > o.top + 0.001 then
					grow(s.part, s.axis :: string, top - o.top)
					o.top = top
					table.insert(raised, s)
				end
				settled[s] = true
				table.insert(layers, o)
			end
			continue
		end
		if it.flat then
			local top = l.top
			local gap = if math.min(l.x1 - l.x0, l.z1 - l.z0) < SMALL_LAYER then SMALL_GAP else LAYER_GAP
			local moved = true
			while moved do
				moved = false
				for _, o in layers do
					if over(o, l) and (math.abs(top - o.top) < gap - 0.001 or (top < o.top and liesOn(l, o))) then
						top = o.top + gap
						moved = true
					end
				end
			end
			if top > l.top then
				local p = it.part
				grow(p, it.axis :: string, top - l.top)
				l.top = top
				table.insert(raised, it)
			end
		else
			-- Anything else that lay on a layer now raised over it (a court's painted lines, a letter)
			-- or that a raised layer has come level with stands as far over it as it did.
			for _, up in raised do
				local o = up.layer
				local tall = l.was - l.low
				if not it.axis and tall > 0.5 then
					-- (A ball standing on it: up as far as the layer went.)
					local by = (o.top - o.was) - (l.top - l.was)
					if by > 0 and math.abs(l.low - o.was) < 0.3 and over(o, l) then
						it.part.CFrame += Vector3.new(0, by, 0)
						l.top += by
					end
				elseif l.was > o.was and l.top < o.top + 0.06 and over(o, l) then
					local by = o.top + math.clamp(l.was - o.was, 0.06, 0.3) - l.top
					if it.axis then
						grow(it.part, it.axis, by)
					else
						it.part.CFrame += Vector3.new(0, by, 0)
					end
					l.top += by
				end
			end
		end
		table.insert(layers, l)
	end
	for _, list in vehicles do
		standOn(list, layers)
	end
	-- A raised layer is taller, so its sides can now reach up beside ones they're level with: those
	-- draw in a hair at a time until they're clear.
	for _, it in raised do
		local p, l = it.part :: BasePart, it.layer :: any
		local cf = p.CFrame
		local along: { [string]: string } = {}
		for name, v in { X = cf.RightVector, Y = cf.UpVector, Z = cf.LookVector } do
			if math.abs(v.X) > 0.999 then
				along.x = name
			elseif math.abs(v.Z) > 0.999 then
				along.z = name
			end
		end
		if not (along.x and along.z) or (p :: Part).Shape ~= Enum.PartType.Block then
			continue
		end
		for _, side in { { "x0", "x", "z0", "z1", 1 }, { "x1", "x", "z0", "z1", -1 }, { "z0", "z", "x0", "x1", 1 }, { "z1", "z", "x0", "x1", -1 } } :: { any } do
			local key, a, lo, hi, inward = side[1], side[2], side[3], side[4], side[5]
			local at = l[key]
			local tries, hit = 0, true
			while hit and tries < 5 do
				hit = false
				for _, other in items do
					local o = other.layer :: any
					if o ~= l and math.abs(o[key] - at) < 0.035 and o.low < l.top - 0.05 and l.low < o.top - 0.05 and o[lo] < l[hi] - 0.05 and l[lo] < o[hi] - 0.05 and other.part.Color ~= p.Color then
						at += inward * 0.08
						tries += 1
						hit = true
						break
					end
				end
			end
			local by = math.abs(at - l[key])
			if by > 0 then
				local name = along[a]
				p.Size -= if name == "X" then Vector3.new(by, 0, 0) elseif name == "Y" then Vector3.new(0, by, 0) else Vector3.new(0, 0, by)
				p.CFrame += if a == "x" then Vector3.new(inward * by / 2, 0, 0) else Vector3.new(0, 0, inward * by / 2)
				l[key] = at
			end
		end
	end
end

-- A mesh loaded from the packs collides as a rough hull (Roblox's default), which would fill in an
-- arch or an open bay. Asks Roblox once per mesh for a copy with precise collisions and gives it to
-- every part using that mesh, one mesh at a time in the background; until then (or if Roblox
-- won't) the part keeps its default.
local precise: { [string]: MeshPart | false } = {}
local waiting: { [string]: { MeshPart } } = {}
local queue: { string } = {}
local working = false

local function applyPrecise(part: MeshPart, with: MeshPart)
	if not part.Parent then
		return
	end
	local size, cf = part.Size, part.CFrame
	if pcall(part.ApplyMesh, part, with) then
		part.Size = size
		part.CFrame = cf
	end
end

local function preciseMesh(part: MeshPart)
	-- (The preview tools' stand-in MeshParts have no MeshId.)
	local ok, id = pcall(function()
		return part.MeshId
	end)
	if not ok or id == "" then
		return
	end
	local have = precise[id]
	if have then
		applyPrecise(part, have)
		return
	elseif have == false then
		return
	end
	local list = waiting[id]
	if not list then
		list = {}
		waiting[id] = list
		table.insert(queue, id)
	end
	table.insert(list, part)
	if working then
		return
	end
	working = true
	task.spawn(function()
		while #queue > 0 do
			local next = table.remove(queue, 1) :: string
			local ok, made = pcall(function()
				return (game:GetService("AssetService") :: any):CreateMeshPartAsync(next, {
					CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
				})
			end)
			precise[next] = if ok and made then made else false
			for _, p in waiting[next] do
				if ok and made then
					applyPrecise(p, made)
				end
			end
			waiting[next] = nil
		end
		working = false
	end)
end

-- Gives a building's own pieces collisions, so a player can walk into an open building (the
-- garage's bays, the workshop), jump on its props and up onto its roof. Glass-thin and tiny bits
-- stay out of it, as do the bars of a ladder (its truss does the climbing, Ladders.add). The big
-- meshes get precise collisions (preciseMesh), the rest keep Roblox's default.
local function solidify(model: Model)
	for _, d in model:GetDescendants() do
		if not d:IsA("BasePart") or d:IsA("TrussPart") or d.Name == "Lot" or NeonTown.isTrim(d) then
			continue
		end
		local s = d.Size
		local solid = d.Transparency < 0.9 and not d:GetAttribute("Ladder") and s.X + s.Y + s.Z >= 1
		d.CanCollide = solid
		if solid and d:IsA("MeshPart") and math.max(s.X, s.Y, s.Z) >= 4 then
			preciseMesh(d)
		end
	end
end

function TownView._buildingModel(self: TownView, b: any, turn: number, g: any, cityTheme: string?): Model?
	local def = data.buildingDef(b.def)
	local level = data.buildingLevel(b)
	local model = blockModel(b, g, turn, level)
	if not model then
		return nil
	end
	-- (Doors of wood, trim of stone and so on: told by the colours it has before its theme.)
	if def.kind ~= "decor" and def.kind ~= "obstacle" then
		TownFinish.apply(model)
	end
	-- In its colour theme, or the city's (CityTint.tsx); the paved lot keeps its own
	-- (but for Neon's).
	local theme = NeonTown.own(cityLook.themeFor(b.tint, cityTheme, def.kind == "decor"), b.uid)
	CityTint.apply(model, theme)
	-- Windows of real-looking glass that light up at night (client/WindowLights).
	Grand.glazeModel(model)
	if def.id == "library" then
		Grand.clearGable(model)
	end
	-- (The nightclub's are its own show's: client/ClubLife.)
	if def.id ~= "club" then
		Grand.lampModel(model)
		if def.id == "lube" then
			Grand.clearLamp(model)
		end
	end
	local w, h, c
	if g then
		w, h = g.w, g.h
		c = self:tileToWorld(g.x + (w - 1) / 2, g.z + (h - 1) / 2)
	else
		w, h = lotSize(def, b.rot)
		c = self:tileToWorld(b.x + (w - 1) / 2, b.z + (h - 1) / 2)
	end
	model:PivotTo(CFrame.new(c) * model:GetPivot())
	-- Where the model stands, for what client/SeasonLook adds to it in another season.
	model:SetAttribute("Base", model:GetPivot())
	local paved = def.kind ~= "decor" and def.kind ~= "obstacle"
	spreadLayers(model, if paved then c.Y + 0.02 * SCALE else nil)
	if paved then
		-- The paved lot under a business or home (World.tsx BuildingLot), level with the asphalt:
		-- one under the whole of a merged block.
		part({
			Name = "Lot",
			-- (A little inside the slabs and yards the models lay out to 0.05 of a unit from the lot's
			-- edge: level with them, their sides flickered.)
			Size = Vector3.new(w * TILE - 0.084 * SCALE, 0.02 * SCALE - LAND_BASE, h * TILE - 0.084 * SCALE),
			CFrame = CFrame.new(c + Vector3.new(0, (0.02 * SCALE + LAND_BASE) / 2, 0)),
			-- (Dark under the Neon theme: a cream lot outshone its glow.)
			Color = if theme and theme.id == NeonTown.ID then Color3.fromHex(NeonTown.PAVING) else PAVING,
			Material = Enum.Material.Pavement,
			CastShadow = false,
			Parent = model,
		})
	end
	-- One invisible box over the lot: what you tap. Players walk through it: the building's own
	-- pieces are what they bump into, stand on and climb (solidify).
	local _, size = model:GetBoundingBox()
	solidify(model)
	local hit = part({
		Name = "Hit",
		Size = Vector3.new(w * TILE * 0.9, math.max(4, size.Y), h * TILE * 0.9),
		CFrame = CFrame.new(c + Vector3.new(0, math.max(4, size.Y) / 2, 0)),
		Transparency = 1,
		CanCollide = false,
		CanTouch = false,
		Parent = model,
	})
	model.PrimaryPart = hit
	-- The Inferno theme (shared/Inferno, the Catacombs' prize): embers drift up off the roof (no
	-- lights: a town of them would cost frames).
	if theme and theme.id == "inferno" then
		local top = part({
			Name = "Embers",
			Size = Vector3.new(w * TILE * 0.6, 0.2, h * TILE * 0.6),
			CFrame = CFrame.new(c + Vector3.new(0, math.max(4, size.Y) - 0.5, 0)),
			Transparency = 1,
			CanCollide = false,
			CanTouch = false,
			CanQuery = false,
			Parent = model,
		})
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Shape = Enum.ParticleEmitterShape.Box
		e.Rate = 2.5
		e.Lifetime = NumberRange.new(2, 3.5)
		e.Speed = NumberRange.new(2, 4)
		e.SpreadAngle = Vector2.new(20, 20)
		e.EmissionDirection = Enum.NormalId.Top
		e.Acceleration = Vector3.new(0.4, 0.6, 0)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.1) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		e.Color = ColorSequence.new(Color3.fromHex("#ffcf6a"), Color3.fromHex("#ff4a12"))
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Parent = top
	end
	-- A tap works a business, and opens a house's or a decoration's upgrades and colours (store
	-- tapBuilding), as on the web; a decoration with neither takes no taps.
	if (def.kind ~= "decor" and def.kind ~= "house") or data.themable(def) then
		local click = Instance.new("ClickDetector")
		click.MaxActivationDistance = 400
		click.MouseClick:Connect(function(player)
			if player.UserId == self.userId then
				self.onTap(b.uid)
			elseif self.onVisit then
				self.onVisit(player, b.uid)
			end
		end)
		click.Parent = hit
	end
	model.Name = b.uid
	-- Streams to players whole, so a building never shows up half drawn.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("Uid", b.uid)
	model:SetAttribute("Def", b.def)
	model:SetAttribute("Name", if g and merge.isLandmark(g) then merge.landmarkName(g) else def.name)
	model:SetAttribute("Level", level)
	-- Quarter turns about its middle (client/SpeedwayLife puts the race and crowd inside it).
	model:SetAttribute("Turn", turn)
	model:SetAttribute("Owner", self.userId)
	model:SetAttribute("Height", size.Y)
	if g then
		model:SetAttribute("Merged", #g.members)
	end
	return model
end

-- The buildings on the map (stored ones wait in the Inventory) and their merged blocks.
local function placed(buildings: { any }): ({ any }, any)
	local list = {}
	for _, b in buildings do
		if not b.stored then
			table.insert(list, b)
		end
	end
	return list, merge.mergeGroups(list)
end

-- A building's far copy: its FAR_PIECES biggest solid pieces (no flat lot paving, glass or
-- trimmings), copied into the town's persistent Far model. Instance streaming only sends a player
-- the buildings within 1,024 studs, so without these the towns further off were empty ground until
-- the player came close; with them every town stands on the skyline from anywhere (Roblox draws
-- far meshes in less detail by itself), and client/TownFar swaps each copy for the real building
-- as it streams in.
local FAR_PIECES = 4
local FAR_MIN = 3 -- studs: pieces thinner than this on any side are left out
function TownView._farCopy(self: TownView, uid: string, model: Model?)
	local old = self.far[uid]
	if old then
		for _, p in old do
			p:Destroy()
		end
		self.far[uid] = nil
	end
	if not model then
		return
	end
	local far = self.folder:FindFirstChild("Far")
	if not far then
		return
	end
	local pieces: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.2 and d.Size.X >= FAR_MIN and d.Size.Y >= FAR_MIN and d.Size.Z >= FAR_MIN then
			table.insert(pieces, d)
		end
	end
	table.sort(pieces, function(a, b)
		return a.Size.X * a.Size.Y * a.Size.Z > b.Size.X * b.Size.Y * b.Size.Z
	end)
	local made = {}
	for i = 1, math.min(FAR_PIECES, #pieces) do
		local copy = pieces[i]:Clone()
		for _, c in copy:GetChildren() do
			c:Destroy()
		end
		copy.Anchored = true
		copy.CanCollide = false
		copy.CanTouch = false
		copy.CanQuery = false
		copy.CastShadow = false
		copy.Name = "Far"
		copy:SetAttribute("Uid", uid)
		copy.Parent = far
		table.insert(made, copy)
	end
	-- A building in the Neon theme keeps a glowing roof line from afar, taller so it still shows:
	-- round the top of its highest wall block, a little under it (over it, the whole roof would glow).
	local line = model:FindFirstChild("NeonRing")
	local wall: BasePart? = nil
	for _, p in made do
		if p:IsA("Part") and p.Shape == Enum.PartType.Block and p.CFrame.UpVector.Y > 0.999 and p.Size.Y >= 5 and (not wall or p.CFrame.Y + p.Size.Y / 2 > wall.CFrame.Y + wall.Size.Y / 2) then
			wall = p
		end
	end
	if line and line:IsA("BasePart") and wall then
		local copy = wall:Clone()
		copy.Size = Vector3.new(wall.Size.X + 0.8, 1.1, wall.Size.Z + 0.8)
		copy.CFrame = wall.CFrame * CFrame.new(0, wall.Size.Y / 2 - 0.9, 0)
		copy.Color = line.Color
		copy.Material = Enum.Material.Neon
		copy.Reflectance = 0
		copy.Parent = far
		table.insert(made, copy)
	end
	self.far[uid] = made
end

function TownView._renderBuildings(self: TownView, buildings: { any }, roadSet: any, cityTheme: string?)
	local seen = {}
	local list, merges = placed(buildings)
	for _, b in list do
		-- A merged block draws once, from its top-left building; the rest draw nothing.
		local owner = merges.owner:get(b.uid)
		if owner and owner ~= b.uid then
			continue
		end
		local g = merges.groups:get(b.uid)
		local turn = if g then merge.groupTurn(g, roadSet) else placement.turnOf(b, roadSet)
		local look = `{b.tint or ""}|{if data.buildingDef(b.def).kind == "decor" then "" else cityTheme or ""}`
		local block = if g then `{g.code}|{g.x}|{g.z}|{#g.members}` else ""
		local key = `{b.def}|{b.x}|{b.z}|{b.rot}|{turn}|{data.buildingLevel(b)}|{block}|{look}`
		seen[b.uid] = true
		local have: { model: Model, key: string }? = self.buildings[b.uid]
		if have and have.key ~= key then
			have.model:Destroy()
			have = nil
		end
		if not have then
			local m = self:_buildingModel(b, turn, g, cityTheme)
			if m then
				m.Parent = (self.folder :: any).Buildings
				have = { model = m, key = key }
				self.buildings[b.uid] = have
			end
			-- (Decor, the benches, trees and fountains, isn't seen from afar.)
			self:_farCopy(b.uid, if data.buildingDef(b.def).kind == "decor" then nil else m)
		end
		if have then
			have.model:SetAttribute("JobEndsAt", b.jobEndsAt)
			have.model:SetAttribute("Car", b.car)
		end
	end
	for uid, have in self.buildings do
		if not seen[uid] then
			have.model:Destroy()
			self.buildings[uid] = nil
			self:_farCopy(uid, nil)
		end
	end
	-- Where the town's nightclubs are ("x,z;x,z", studs), on the town folder, for the club's music
	-- (client/Sounds/Club): the building models only stream to a player near them, so a club at the
	-- far side of the town, or in a town seen from the bird's-eye view, wasn't on the player's
	-- screen and its music never played. The folder itself always is.
	local clubs = {}
	for _, have in self.buildings do
		if have.model:GetAttribute("Def") == "club" then
			local hit = have.model:FindFirstChild("Hit")
			local at = if hit and hit:IsA("BasePart") then hit.Position else have.model:GetPivot().Position
			table.insert(clubs, `{math.round(at.X)},{math.round(at.Z)}`)
		end
	end
	table.sort(clubs)
	local value = table.concat(clubs, ";")
	if self.folder:GetAttribute("Clubs") ~= value then
		self.folder:SetAttribute("Clubs", value)
	end
end

-- Cars: each driver parks in front of the business it works at; the rest line up by the garage.
-- A merged block's drivers park side by side along its front, a row further out when the front is full.
local CAR_GAP = 13

function TownView._renderCars(self: TownView, cars: { any }, buildings: { any }, roadSet: any)
	local workAt: { [string]: any } = {}
	local garage
	local list, merges = placed(buildings)
	-- Each merged block's drivers, in order, for their places along its front.
	local slot: { [string]: number } = {}
	local drivers: { [string]: number } = {}
	for _, b in list do
		if b.car then
			workAt[b.car] = b
			local owner = merges.owner:get(b.uid)
			if owner then
				drivers[owner] = (drivers[owner] or 0) + 1
				slot[b.car] = drivers[owner]
			end
		end
		if b.def == "garage" then
			garage = b
		end
	end
	local seen = {}
	local queue = 0
	for _, car in cars do
		seen[car.uid] = true
		local at = workAt[car.uid]
		local cf: CFrame
		local g = at and merges.groups:get(merges.owner:get(at.uid) or "")
		if g then
			local turn = merge.groupTurn(g, roadSet)
			local c = self:tileToWorld(g.x + (g.w - 1) / 2, g.z + (g.h - 1) / 2)
			local facing = CFrame.Angles(0, turn * math.pi / 2, 0)
			local across = (if turn % 2 == 1 then g.h else g.w) * TILE
			local depth = (if turn % 2 == 1 then g.w else g.h) * TILE / 2
			local per = math.max(1, math.floor(across / CAR_GAP))
			local n = math.min(per, drivers[g.anchor.uid])
			local i = slot[car.uid] - 1
			local row, k = i // per, i % per
			cf = CFrame.new(c) * facing * CFrame.new((k - (n - 1) / 2) * CAR_GAP, 0, depth + TILE * 0.3 + row * 7) * CFrame.Angles(0, math.pi / 2, 0)
		elseif at then
			local def = data.buildingDef(at.def)
			local turn = placement.turnOf(at, roadSet)
			local w, h = lotSize(def, at.rot)
			local c = self:tileToWorld(at.x + (w - 1) / 2, at.z + (h - 1) / 2)
			-- The front of a building faces +Z before it turns; park just past it, sideways.
			local facing = CFrame.Angles(0, turn * math.pi / 2, 0)
			local depth = (if turn % 2 == 1 then w else h) * TILE / 2
			cf = CFrame.new(c) * facing * CFrame.new(0, 0, depth + TILE * 0.3) * CFrame.Angles(0, math.pi / 2, 0)
		elseif garage then
			local c = self:tileToWorld(garage.x + 0.5, garage.z + 0.5)
			local row, colN = queue // 6, queue % 6
			cf = CFrame.new(c + Vector3.new((colN - 2.5) * 7, 0, TILE * 1.4 + row * 14))
			queue += 1
		else
			cf = CFrame.new(self.origin + Vector3.new(queue * 8, 0, 0))
			queue += 1
		end
		local job = Paint.jobOf(car)
		local key = `{car.model}|{Paint.key(job)}|{Paint.hatName(car.hat) or ""}|{Mods.key(car.mods)}|{Panels.key(car.panels)}|{Trim.key(car.trim)}|{Skins.key(car.skin, car.modSkin)}`
		-- A car's mod and custom paint meshes load the first time it needs them; it's drawn again
		-- once they're in.
		if ((car.mods and #car.mods > 0) or Panels.key(car.panels) ~= "") and not Builder.modsReady(car.model) then
			key ..= "|waiting"
			if not self.waiting[car.model] then
				self.waiting[car.model] = true
				task.spawn(function()
					Builder.loadFor(car.model)
					self.waiting[car.model] = nil
					if self.last and self.folder.Parent then
						self:render(self.last)
					end
				end)
			end
		end
		local have: { model: Model, key: string }? = self.cars[car.uid]
		if have and have.key ~= key then
			have.model:Destroy()
			have = nil
		end
		if not have then
			local m = Builder.build(car.model)
			if m then
				Paint.apply(m, job, if type(job.stripe) == "string" then Builder.build(`stripe:{car.model}`) else nil)
				Panels.apply(m, car.model, car.panels, job.finish, Builder.build)
				Trim.apply(m, car.model, car.trim, job.color)
				Paint.wearHat(m, car.model, car.hat, Builder.build)
				Mods.fit(m, car.model, car.mods, Builder.build)
				Skins.apply(m, car.skin, car.modSkin)
				m.Name = car.uid
				m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
				m:SetAttribute("Uid", car.uid)
				m:SetAttribute("Model", car.model)
				m.Parent = (self.folder :: any).Cars
				have = { model = m, key = key }
				self.cars[car.uid] = have
			end
		end
		if have then
			have.model:PivotTo(cf)
		end
	end
	for uid, have in self.cars do
		if not seen[uid] then
			have.model:Destroy()
			self.cars[uid] = nil
		end
	end
end

-- Draws the town as a save describes it.
function TownView.render(self: TownView, save: any)
	self.last = save
	self.folder:SetAttribute("TownName", save.townName)
	self:_renderLights(save.lights)
	local list = save.roads or {}
	-- In the shared world, the lane from the town's roads out to the world's (shared/TownLink):
	-- drawn as road, but never part of the save, so buildings still face only the town's own roads.
	local drawn, lane, past = list, {}, nil
	if TownView.sharedGround then
		local all
		all, lane, past = TownLink.roadsFor(self.origin.X, self.origin.Z, list, TownLink.blockedOf(save.buildings or {}, data.buildingDef))
		drawn = table.clone(list)
		for _, k in lane do
			table.insert(drawn, k)
		end
		self:_renderRoads(all, past)
	else
		self:_renderRoads(list)
	end
	-- For the players' screens: the countryside's wild plants keep off it (client/WorldLife).
	self.folder:SetAttribute("Link", table.concat(lane, ";"))
	self:_renderLand(save.land or {}, lane)
	local roadSet = lualib.__TS__New(lualib.Set, list)
	self:_renderBuildings(save.buildings or {}, roadSet, save.cityTheme)
	self:_renderLawn(save.land or {}, drawn, save.buildings or {})
	self:_renderCars(save.cars or {}, save.buildings or {}, roadSet)
	self:_publishLife(save)
	self:ageRoads()
end

-- Draws again the buildings and cars built with stand-in boxes, once their shapes are in (a new
-- server lets players in before its last few packs: Builder.loadMeshes). Returns how many.
function TownView.redrawBoxed(self: TownView): number
	local n = 0
	for _, list in { self.buildings, self.cars } :: { any } do
		for _, have in list do
			if Builder.boxed(have.model) then
				have.key = "boxed"
				n += 1
			end
		end
	end
	for key, m in self.roads do
		if Builder.boxed(m) then
			m:Destroy()
			self.roads[key] = nil
			n += 1
		end
	end
	if n > 0 and self.last and self.folder.Parent then
		self:render(self.last)
	end
	return n
end

-- What other players' screens need to drive this town's cars round its roads (client/AwayLife):
-- the roads, the buildings the traffic parks at and turns by, and the cars with their speed (PI),
-- the town's traffic pace and whether each is stalled. Only the town's owner runs its traffic
-- from the save itself (client/TownLife).
function TownView._publishLife(self: TownView, save: any)
	local buildings = {}
	for _, b in save.buildings or {} do
		table.insert(buildings, { uid = b.uid, def = b.def, x = b.x, z = b.z, rot = b.rot, car = b.car })
	end
	local cars = {}
	for _, c in save.cars or {} do
		local ok, pi = pcall(function()
			return data.performance(data.carDef(c.model), c.upgrades, c.mods)
		end)
		table.insert(cars, {
			uid = c.uid,
			model = c.model,
			pi = if ok and type(pi) == "number" then pi else 30,
			stalled = (c.flat or c.lowFuel) and true or false,
		})
	end
	local okPace, pace = pcall(function()
		return trafficLevel.townTraffic(save).pace
	end)
	local text = HttpService:JSONEncode({
		roads = save.roads or {},
		buildings = buildings,
		cars = cars,
		pace = if okPace and type(pace) == "number" then pace else 1,
	})
	if self.folder:GetAttribute("Life") ~= text then
		self.folder:SetAttribute("Life", text)
	end
end

TownView.MEADOW = MEADOW
TownView.GRASS = GRASS
TownView.groundTexture = groundTexture

return TownView
