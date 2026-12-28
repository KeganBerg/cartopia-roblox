--!strict
--!native
-- Builds the countryside round the shared world (shared/Landscape has its shape) into Roblox:
-- the ground as Terrain (smooth hills, cuttings, the lake's water, the roads' asphalt laid into
-- it, so nothing lies flat on anything else and nothing flickers), the bridge over the lake as
-- parts, and the trees as the towns' own pine and oak models, scaled up.
--
-- Terrain draws cheaply (Roblox keeps a low-detail copy for far away, and streams the rest), and
-- the trees stream in and out as players come near (StreamingMesh shows far ones as a rough
-- copy). It's built in the background after the world, a slice at a time, so the server never
-- stalls; the land past the ring road is only reached by driving out to it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Land = require(Shared:WaitForChild("Landscape")) :: any
local Fishing = require(Shared:WaitForChild("Fishing")) :: any
local FishingDeck = require(Shared:WaitForChild("FishingDeck")) :: any
local Edge = require(Shared:WaitForChild("MetroEdge")) :: any
local Desert = require(Shared:WaitForChild("Desert")) :: any
local CliffLab = require(Shared:WaitForChild("CliffLab")) :: any
local Snowcrest = require(Shared:WaitForChild("Snowcrest")) :: any
local Valley = require(Shared:WaitForChild("LostValley")) :: any
local Blackgull = require(Shared:WaitForChild("Blackgull")) :: any
local GroundBlend = require(Shared:WaitForChild("GroundBlend")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local RoadLook = require(Shared:WaitForChild("RoadLook")) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Wires = require(Shared:WaitForChild("Wires")) :: any

-- The ground at (x, z): shared/Landscape's inside the world, shared/MetroEdge's round Velora
-- City past the world's edge (the city's own ground counts as its, so the columns at its edge see
-- level neighbours).
-- (And the Sundown Badlands' past its +x/+z corner, shared/Desert; Snowcrest Peaks' past its
-- +x/-z corner, shared/Snowcrest; the Lost Valley's behind its -x/+z corner's cliffs, shared/LostValley;
-- Blackgull's behind its -z cliffs, shared/Blackgull.)
local function blackgullAt(x: number, z: number): boolean
	return Blackgull.OPEN and Blackgull.near(x, z)
end
local function valleyAt(x: number, z: number): boolean
	return Valley.OPEN and Valley.near(x, z)
end
local function sampleAt(x: number, z: number): any
	if valleyAt(x, z) then
		return Valley.sample(x, z)
	end
	if blackgullAt(x, z) then
		return Blackgull.sample(x, z)
	end
	if math.max(math.abs(x), math.abs(z)) > Land.REACH then
		if Edge.near(x, z, 40) then
			-- (Pressed down under the suburbs' streets, which are parts: shared/SuburbStreets.)
			local e = Edge.sample(x, z)
			e.h -= Edge.bed(x, z, e.road)
			return e
		elseif Desert.near(x, z, 40) then
			return Desert.sample(x, z)
		elseif Snowcrest.near(x, z, 40) then
			return Snowcrest.sample(x, z)
		end
	end
	return Land.sample(x, z)
end
local function insideAt(x: number, z: number): boolean
	-- (Not beside the highway past its exits: its ground is parts there, shared/MetroEdge.ground.)
	return Land.inside(x, z) or (Edge.inside(x, z) and not Edge.solid(x, z, 3)) or Desert.inside(x, z) or Snowcrest.inside(x, z) or valleyAt(x, z) or blackgullAt(x, z)
end
local function materialAt(x: number, z: number, s: any, slope: number, season: string?): string
	if valleyAt(x, z) then
		return Valley.material(x, z, s, slope, season)
	end
	if blackgullAt(x, z) then
		return Blackgull.material(x, z, s, slope, season)
	end
	if Edge.inside(x, z) then
		return Edge.material(x, z, s, slope, season)
	end
	if Desert.inside(x, z) then
		-- (Its ground types frayed into each other: shared/GroundBlend.)
		return GroundBlend.desert(x, z, s, slope, season)
	end
	if Snowcrest.inside(x, z) then
		return Snowcrest.material(x, z, s, slope, season)
	end
	return Land.material(x, z, s, slope, season)
end

local Landscape = {}

local V = 4 -- a voxel's size
local CHUNK = 32 -- voxels across a chunk (128 studs)
local CLIFF = 24 -- a column with more of its side than this showing is a cliff's face (12 is level ground's)
local SAMPLE = 2 -- the shape is worked out every SAMPLE voxels (8 studs) and filled in between
-- Roblox draws a column's surface about half a voxel above its filled height (measured in Studio,
-- 2026-12-14: everything set on shared/Landscape's ground sank ~2 studs into it), so the fill
-- stops that much lower and the drawn ground lies where Landscape.sample says.
local SURFACE_LIFT = V / 2
-- Winter's ice (Land.iceLine): flush with the ground at its ragged edge, up to the lake's level once
-- the ground under it lies this many studs deeper than the edge.
local ICE_RISE = 3

local function smoothstep(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end
local APRON = 16 -- how far out in front of each of its portals the ground is taken exactly (see chunk)
local FLOOR_IN = 6 -- how far in from each portal's face the tunnel keeps a Terrain floor (see chunk)
local FLOOR_DEEP = 12 -- ... that deep under its road

local MATERIALS: { [string]: Enum.Material } = {
	Asphalt = Enum.Material.Asphalt,
	Pavement = Enum.Material.Pavement,
	Sand = Enum.Material.Sand,
	Snow = Enum.Material.Snow,
	Rock = Enum.Material.Rock,
	Slate = Enum.Material.Slate,
	Ground = Enum.Material.Ground,
	Grass = Enum.Material.Grass,
	LeafyGrass = Enum.Material.LeafyGrass,
	Mud = Enum.Material.Mud,
	-- (The desert's red rock. Of the nine stones tried on the same cliff, the only one that draws
	-- red, smooth and layered: Concrete comes out beige and blocky, Slate mauve, Studio 2026-12-26.)
	Sandstone = Enum.Material.Sandstone,
	Limestone = Enum.Material.Limestone,
	Salt = Enum.Material.Salt,
	-- (Snowcrest Peaks' frozen lake and glacier, shared/Snowcrest.)
	Ice = Enum.Material.Ice,
	Glacier = Enum.Material.Glacier,
}

-- The farmland's crops (LeafyGrass) through the year.
local CROP = { spring = "#9ccc65", summer = "#d8bd62", fall = "#c99a4c", winter = "#c9b98a" }

-- The Terrain's colours: the meadow's own green (frosted in winter) so the land runs on from the
-- towns' ground, every road's asphalt, the kerbs, and natural rock, sand and snow.
local function colours(terrain: Terrain, meadow: Color3, season: string?)
	terrain:SetMaterialColor(Enum.Material.Grass, meadow)
	-- (Bare earth: in winter plain brown, as mixed with the frosted meadow it drew olive on the snow.)
	terrain:SetMaterialColor(Enum.Material.Ground, if season == "winter" then Color3.fromHex("#85786a") else meadow:Lerp(Color3.fromHex("#6d5a45"), 0.55))
	-- (Every road's look, shared/RoadLook: Terrain's own colour for it, matched to the road parts.)
	terrain:SetMaterialColor(Enum.Material.Asphalt, Color3.fromHex(RoadLook.TERRAIN_HEX))
	terrain:SetMaterialColor(Enum.Material.Pavement, Color3.fromHex("#d6d2c8"))
	-- (In winter the rock is frost-dusted, a lighter cool grey: the warm grey read from up high as one
	-- long brown band along the cliffs round Velora, hard against the snow. Keep tools/landfar/dump.luau in step.)
	local winter = season == "winter"
	terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromHex(if winter then "#a4a6ab" else "#8a8580"))
	terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromHex(if winter then "#b2b6bc" else "#9a948b"))
	terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromHex(CROP[season or "summer"] or CROP.summer))
	terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromHex("#6b5038"))
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromHex("#d9c9a0"))
	-- The Sundown Badlands' red rock, pale hardpan and salt (shared/Desert; only there and on the
	-- rim by the +x/+z corner). Keep tools/landfar/dump.luau in step.
	terrain:SetMaterialColor(Enum.Material.Sandstone, Color3.fromHex(Desert.COLOURS.Sandstone))
	terrain:SetMaterialColor(Enum.Material.Limestone, Color3.fromHex(Desert.COLOURS.Limestone))
	terrain:SetMaterialColor(Enum.Material.Salt, Color3.fromHex(Desert.COLOURS.Salt))
	terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromHex("#f4f7fa"))
	terrain:SetMaterialColor(Enum.Material.Glacier, Color3.fromHex("#b9e1f5"))
	-- The frozen lake is Terrain Ice (Glacier's white grain read as snowy sand from the bridge, Kegan
	-- 2026-12-21), the same clear blue as the meadow's ponds (server/MeadowGround POND_COLOUR).
	-- Keep tools/landfar/dump.luau in step.
	terrain:SetMaterialColor(Enum.Material.Ice, Color3.fromHex("#8fc8e8"))
	terrain.WaterColor = Color3.fromHex("#2f8fb5")
	terrain.WaterTransparency = 0.35
	terrain.WaterWaveSize = 0.08
	terrain.WaterWaveSpeed = 6
	terrain.WaterReflectance = 0.6
	-- No grass blades: thousands of them, all over the land, cost every screen. Only plugins may
	-- write Decoration (a game script errors "lacking capability PluginOrOpenCloud"), so try it.
	pcall(function()
		(terrain :: any).Decoration = false
	end)
end

-- Once the chunks under the hidden door in the south cliffs stand, what it's made of is told to the
-- clients, who open and shut it (shared/CliffLab.packRock).
local labParts = 0
local function labRock(terrain: Terrain, x0: number, z0: number)
	local R, S = CliffLab.ROCK, CHUNK * V
	local x1, y1, z1 = R.x + R.nx * V, R.y + R.ny * V, R.z + R.nz * V
	if x0 >= x1 or x0 + S <= R.x or z0 >= z1 or z0 + S <= R.z then
		return
	end
	labParts += 1
	local across = math.floor((x1 - 1) / S) - math.floor(R.x / S) + 1
	local along = math.floor((z1 - 1) / S) - math.floor(R.z / S) + 1
	if labParts < across * along then
		return
	end
	local mats, full = terrain:ReadVoxels(Region3.new(Vector3.new(R.x, R.y, R.z), Vector3.new(x1, y1, z1)), V)
	local numbers = {}
	for x = 1, R.nx do
		numbers[x] = {}
		for y = 1, R.ny do
			numbers[x][y] = {}
			for z = 1, R.nz do
				numbers[x][y][z] = mats[x][y][z].Value
			end
		end
	end
	ReplicatedStorage:SetAttribute(CliffLab.ROCK_KEY, CliffLab.packRock(numbers, full))
end

-- One chunk of ground: x0, z0 its corner (studs, on the voxel grid).
local function chunk(terrain: Terrain, x0: number, z0: number, season: string?)
	-- Samples every SAMPLE voxels, one row past each side (for slopes and cliff sides).
	local ns = CHUNK // SAMPLE + 3
	local hs: { { number } } = {}
	local roads: { { number } } = {}
	local lakes: { { number } } = {}
	local yards: { { number } } = {}
	local any = false
	-- (The Lost Valley's: how far its river and its paths are, shared/LostValley.)
	local lost = Valley.OPEN and Valley.near(x0 + CHUNK * V / 2, z0 + CHUNK * V / 2, CHUNK * V)
	-- (Blackgull's: how far its road is, shared/Blackgull. The two are nowhere near each other.)
	local gull = Blackgull.OPEN and Blackgull.near(x0 + CHUNK * V / 2, z0 + CHUNK * V / 2, CHUNK * V)
	local rivers: { { number } } = {}
	local paths: { { number } } = {}
	for i = 1, ns do
		local hr, rr, lr, yr = {}, {}, {}, {}
		local vr: { number }, pr: { number } = {}, {}
		for j = 1, ns do
			local x, z = x0 + (i - 2) * SAMPLE * V, z0 + (j - 2) * SAMPLE * V
			if insideAt(x, z) or insideAt(x + SAMPLE * V, z + SAMPLE * V) then
				any = true
			end
			local s = sampleAt(x, z)
			hr[j], rr[j], lr[j], yr[j] = s.h, s.road, s.lake, math.min(s.yard or 1000, 1000)
			if lost or gull then
				vr[j], pr[j] = math.min(s.river or 200, 200), math.min(s.path or 200, 200)
			end
		end
		hs[i], roads[i], lakes[i], yards[i] = hr, rr, lr, yr
		rivers[i], paths[i] = vr, pr
	end
	if not any then
		return
	end
	-- Each voxel column's values, filled in between the samples. (u, v: voxel columns from the
	-- chunk's corner, -1..CHUNK so the edges see their neighbours.)
	local function at(grid: { { number } }, u: number, v: number): number
		-- (Sample i sits at voxel (i - 2) * SAMPLE's corner; a column's middle is half a voxel in.)
		local fu, fv = u / SAMPLE + 2 + 0.5 / SAMPLE, v / SAMPLE + 2 + 0.5 / SAMPLE
		local iu, iv = math.clamp(math.floor(fu), 1, ns - 1), math.clamp(math.floor(fv), 1, ns - 1)
		local tu, tv = fu - iu, fv - iv
		local a, b = grid[iu][iv], grid[iu + 1][iv]
		local c, d = grid[iu][iv + 1], grid[iu + 1][iv + 1]
		return (a + (b - a) * tu) + ((c + (d - c) * tu) - (a + (b - a) * tu)) * tv
	end
	local H: { { number } } = {}
	for u = -1, CHUNK do
		local row = {}
		for v = -1, CHUNK do
			row[v + 2] = at(hs, u, v)
		end
		H[u + 2] = row
	end
	local top, bottom = -math.huge, math.huge
	local tops: { { number } } = {}
	local floors: { { number } } = {}
	local mats: { { Enum.Material } } = {}
	local wet: { { boolean } } = {}
	-- Columns in the Old Granite Quarry's rock (Land.inQuarry): it shows its strata, course by
	-- course down every face, not one plain fill.
	local quarry: { { boolean } } = {}
	-- The Hollow Peak Tunnel's bore (shared/Landscape.bore): in its columns, the bore's roof (no
	-- Terrain under it: the tunnel's road is a deck of parts, shared/OldRoad).
	local boreRoof: { { number } } = {}
	-- ... and close to each portal, the floor's top and material (see FLOOR_IN).
	local boreFloor: { { number } } = {}
	local boreFloorMat: { { Enum.Material } } = {}
	-- The Lucky Strike Mine's hill over its tunnel (by column): its top and what it's made of there.
	-- (Cut open to the sky, the tunnel left a slot up the whole cliff over its portal, audit 2026-12-26.)
	local overTop: { [number]: number }, overMat: { [number]: Enum.Material } = {}, {}
	-- ... and how far up it starts (the Lost Valley's tunnel's arched roof; the mine's is level).
	local overFrom: { [number]: number } = {}
	-- The Lost Valley's river, over its columns.
	local levels: { [number]: number } = {}
	-- ... and the columns beside its tunnel, whose sides show inside it: bare rock, never the snow on top.
	local beside: { [number]: number } = {} -- (up to this height)
	local boring = lost and Valley.nearTunnel(x0 + CHUNK * V / 2, z0 + CHUNK * V / 2, CHUNK * V)
	-- (Blackgull's tunnel is bored the same way.)
	local Bored = Valley
	if gull and Blackgull.nearTunnel(x0 + CHUNK * V / 2, z0 + CHUNK * V / 2, CHUNK * V) then
		boring, Bored = true, Blackgull
	end
	-- Winter: where the lake is iced over, the ice's fill height (see Land.iceLine).
	local frozen = season == "winter"
	local icy: { { number } } = {}
	local T = Land.TUNNEL
	local nearBore = false
	do
		local S = CHUNK * V
		local s, c = Land.tunnelFrame(x0 + S / 2, z0 + S / 2)
		nearBore = s > -S and s < T.len + S and math.abs(c) < T.BORE + S
	end
	-- (And the hidden mouth in the south cliffs, Land.labBore: the same, at one end only.)
	local L = Land.LAB
	local nearLab = x0 + CHUNK * V > L.x - L.HALF - 8 and x0 < L.x + L.HALF + 8 and z0 + CHUNK * V > L.face - APRON and z0 < L.back + 4
	-- (And the Lucky Strike Mine's tunnel cut, shared/Desert.mineCut: narrower than SAMPLE * V, so
	-- filled in between samples it vanished and left the portal against rock, Studio 2026-12-26.)
	local cut = nil
	do
		local S = CHUNK * V
		if Desert.near(x0 + S / 2, z0 + S / 2, S) then
			local mc = Desert.mineCut()
			if mc then
				local mx, mz = Desert.toWorld(mc[1], mc[2])
				if math.abs(mx - (x0 + S / 2)) < S + 30 and math.abs(mz - (z0 + S / 2)) < S + 30 then
					cut = mc
				end
			end
		end
	end
	local nearMouth = false
	for _, c in Land.CAMPS do
		if c.kind == "quarry" and math.abs(c.x - (x0 + CHUNK * V / 2)) < CHUNK * V / 2 + 90 and math.abs(c.z - (z0 + CHUNK * V / 2)) < CHUNK * V / 2 + 90 then
			nearMouth = true
		end
	end
	for u = 0, CHUNK - 1 do
		local tr, fr, mr, wr = {}, {}, {}, {}
		local qr = {}
		quarry[u + 1] = qr
		local brr, fl, flm = {}, {}, {}
		boreRoof[u + 1], boreFloor[u + 1], boreFloorMat[u + 1] = brr, fl, flm
		local ir = {}
		icy[u + 1] = ir
		for v = 0, CHUNK - 1 do
			local x, z = x0 + u * V + V / 2, z0 + v * V + V / 2
			local h = H[u + 2][v + 2]
			if not insideAt(x, z) then
				tr[v + 1] = nil :: any
				continue
			end
			local apron = false
			local exact = nil
			if nearBore then
				-- Right in front of each portal the ground is the road, but the mountain rises a few
				-- studs past the face: H, filled in between samples SAMPLE * V apart, ran up the
				-- mountain there, and left a ledge of rock up to 8 studs high across the road at the
				-- west portal's mouth (and a bump at the east one), which stopped every car (Kegan,
				-- 2026-12-18: rocks in the mouth, "Finish to Highvale"). There it takes the ground's
				-- own height.
				local s, c = Land.tunnelFrame(x, z)
				local out = if s < 0 then -s else s - T.len
				if out > 0 and out < APRON and math.abs(c) <= T.BORE then
					exact = sampleAt(x, z)
					h = math.min(h, exact.h)
					apron = true
				end
			end
			if nearLab and z < L.face and z > L.face - APRON and math.abs(x - L.x) <= L.HALF then
				exact = sampleAt(x, z)
				h = math.min(h, exact.h)
				apron = true
			end
			if cut then
				local cu, cv = Desert.frame(x, z)
				local du, dv = cu - cut[1], cv - cut[2]
				local along, side = du * cut[3] + dv * cut[4], -du * cut[4] + dv * cut[3]
				if along > -6 and along < Desert.MINE_TUNNEL + 2 and math.abs(side) < 8 then
					exact = sampleAt(x, z)
					h = exact.h
					apron = true
					local hill = Desert.sample(x, z, true)
					if hill.h > h + Desert.MINE_ROOF then
						local key = u * CHUNK + v + 1
						overTop[key] = hill.h
						overFrom[key] = h + Desert.MINE_ROOF
						overMat[key] = MATERIALS[materialAt(x, z, hill, 1.5, season)] or Enum.Material.Rock
						top = math.max(top, hill.h)
					end
				end
			end
			-- (And the quarry mine's mouth, Land.quarryMouth.)
			local mouth, slot, closed = nil, false, nil
			if nearMouth then
				mouth, slot, closed = Land.quarryMouth(x, z)
				if mouth then
					exact = sampleAt(x, z)
					-- (The next bench's face stands forward over the slot's far end in places: not in the tunnel.)
					h = if slot then mouth else exact.h
					if closed then
						local key = u * CHUNK + v + 1
						overTop[key], overFrom[key] = exact.h, closed
						overMat[key] = MATERIALS[materialAt(x, z, exact, 1.5, season)] or Enum.Material.Rock
						top = math.max(top, exact.h)
					end
					apron = true
				end
			end
			local side = math.huge -- the tunnel's floor beside this column
			if boring then
				local floor, roof = Bored.bore(x, z)
				if floor and roof then
					local key = u * CHUNK + v + 1
					if h > roof + Bored.TUNNEL_SKIN then
						overTop[key], overFrom[key] = h, roof
						overMat[key] = MATERIALS[materialAt(x, z, { h = h, road = 9999, lake = 9 }, 1.5, season)] or Enum.Material.Rock
						top = math.max(top, h)
					end
					h = floor
					apron = true
				else
					for _, n in { { V, 0 }, { -V, 0 }, { 0, V }, { 0, -V }, { V, V }, { -V, -V }, { V, -V }, { -V, V } } do
						side = math.min(side, Bored.bore(x + n[1], z + n[2]) or math.huge)
					end
					if side < h - 14 then
						beside[u * CHUNK + v + 1] = side + Bored.TUNNEL_HIGH + 6
					end
				end
			end
			local l, r, dn, up = H[u + 1][v + 2], H[u + 3][v + 2], H[u + 2][v + 1], H[u + 2][v + 3]
			-- (In front of a portal the road's own surface, not bare rock off the mountain's slope.)
			local slope = if apron then 0 else math.sqrt((r - l) ^ 2 + (up - dn) ^ 2) / (2 * V)
			-- (There the road's own distance too: filled in between samples, some of them over the
			-- tunnel where the old road is under the mountain, it read far off the road and laid a
			-- strip of snow across the road at each mouth, Studio 2026-12-21.)
			local s: any = { h = h, road = if exact then exact.road else at(roads, u, v), lake = at(lakes, u, v), yard = at(yards, u, v) }
			if lost or gull then
				s.river, s.path = at(rivers, u, v), at(paths, u, v)
			end
			local m = MATERIALS[if apron and boring then Bored.tunnelFloor(x, z, season) else materialAt(x, z, s, slope, season)] or Enum.Material.Grass
			local water = s.lake < 1 and h < Land.WATER
			if frozen then
				-- Winter: the lake is ice (Terrain Ice), out to a ragged line up its shores (Land.iceLine, not the
				-- water's straight line along the cove's even beach, Studio 2026-12-21). At that line
				-- the ice lies flush with the ground and rises to the lake's level (as the water's top
				-- drawn, the same as before) as the ground falls away under it; no water under it.
				water = false
				if s.lake < 1.3 then
					local line = Land.iceLine(x, z)
					if h < line then
						ir[v + 1] = line - SURFACE_LIFT + (Land.WATER - (line - SURFACE_LIFT)) * smoothstep(0, ICE_RISE, line - h)
					end
				end
			end
			local level = if lost and not apron and valleyAt(x, z) then Valley.water(x, z, h) else nil
			if level then
				water = true
				levels[u * CHUNK + v + 1] = level
				top = math.max(top, level)
			end
			-- Solid down past the lowest neighbour, so cliffs and cuttings have sides; no deeper.
			-- (The diagonal neighbours too: down a cliff running diagonally, the desert's are, the shell's
			-- voxels only met corner to corner, which drew as rows of dark holes, Studio 2026-12-26.)
			local low = math.min(h, l, r, dn, up, H[u + 1][v + 1], H[u + 1][v + 3], H[u + 3][v + 1], H[u + 3][v + 3], side) - 12
			if mouth then
				low = math.min(low, mouth - 12)
				if slot then
					m = Enum.Material.Ground -- (under cover: no snow in the tunnel)
				end
			end
			if nearLab and Land.labSkin(x, z) then
				-- (The hidden door is solid right down: further in, the rim is only a shell.)
				low = math.min(low, L.floor - FLOOR_DEEP)
			end
			tr[v + 1], fr[v + 1], mr[v + 1], wr[v + 1] = h, low, m, water
			qr[v + 1] = math.abs(x) > Land.REACH - Land.RIM and Land.inQuarry(x, z)
			top = math.max(top, if water or ir[v + 1] then math.max(h, Land.WATER) else h)
			bottom = math.min(bottom, low)
			if nearLab then
				local bt, br = Land.labBore(x, z)
				if bt and br then
					brr[v + 1] = br
					if z < L.face + L.SKIN + FLOOR_IN then
						fl[v + 1], flm[v + 1] = bt, Enum.Material.Ground
						bottom = math.min(bottom, bt - FLOOR_DEEP)
					end
				end
			end
			if nearBore then
				local bt, br = Land.bore(x, z)
				if bt and br then
					brr[v + 1] = br
					-- Just inside each face the outside road runs on a few studs under the deck's
					-- end, so it meets the deck level (the Terrain's edge falls away over a voxel or
					-- so wherever it stops: a 2-stud step down at the east portal, a rough strip at
					-- the west one, Studio 2026-12-21).
					local s = Land.tunnelFrame(x, z)
					if s < FLOOR_IN or s > T.len - FLOOR_IN then
						local _, c = Land.tunnelFrame(x, z)
						fl[v + 1], flm[v + 1] = bt, if math.abs(c) <= T.ROAD + 1 then Enum.Material.Asphalt else Enum.Material.Pavement
						bottom = math.min(bottom, bt - FLOOR_DEEP)
					end
				end
			end
		end
		tops[u + 1], floors[u + 1], mats[u + 1], wet[u + 1] = tr, fr, mr, wr
	end
	if top == -math.huge then
		return
	end
	local y0 = math.floor(bottom / V) * V
	local y1 = math.ceil((top + V) / V) * V
	local ny = (y1 - y0) // V
	local material, occupancy = {}, {}
	local Air, Water, Ice = Enum.Material.Air, Enum.Material.Water, Enum.Material.Ice
	for u = 1, CHUNK do
		local mx, ox = {}, {}
		for y = 1, ny do
			local my, oy = table.create(CHUNK, Air), table.create(CHUNK, 0)
			mx[y], ox[y] = my, oy
		end
		material[u], occupancy[u] = mx, ox
		for v = 1, CHUNK do
			local h = tops[u][v]
			if h == nil then
				continue
			end
			local floor, m, water = floors[u][v], mats[u][v], wet[u][v]
			local ice = icy[u][v]
			local br, bf = boreRoof[u][v], boreFloor[u][v]
			local over = overTop[(u - 1) * CHUNK + v]
			local from = overFrom[(u - 1) * CHUNK + v]
			local WATER = levels[(u - 1) * CHUNK + v] or Land.WATER
			for y = 1, ny do
				local lo = y0 + (y - 1) * V
				local hi = lo + V
				if br and bf and lo + V / 2 < bf and hi > bf - FLOOR_DEEP then
					local solid = math.clamp((bf - SURFACE_LIFT - lo) / V, 0, 1)
					if solid > 0 then
						material[u][y][v], occupancy[u][y][v] = if bf - hi > V * 1.5 then Enum.Material.Ground else boreFloorMat[u][v], solid
					end
					continue
				end
				-- The tunnel: nothing up to its roof, then the mountain as it is. (Further in than
				-- FLOOR_IN, no Terrain floor under its road: Roblox draws distant Terrain coarsely, and a floor slab hanging in
				-- the hollow mountain swelled up into a grey rock plug across the tunnel ahead,
				-- Studio 2026-12-20. Its road is a deck of parts, shared/OldRoad.)
				if br and lo + V / 2 < br then
					continue
				end
				if hi <= floor then
					continue
				end
				if over and from and lo >= from then
					local solid = math.clamp((over - SURFACE_LIFT - lo) / V, 0, 1)
					if solid > 0 then
						material[u][y][v], occupancy[u][y][v] = if boring and over - hi > V * 1.5 and lo < from + 14 then Enum.Material.Rock else overMat[(u - 1) * CHUNK + v], solid
					end
					continue
				end
				local solid = math.clamp((h - SURFACE_LIFT - lo) / V, 0, 1)
				local iced = if ice then math.clamp((ice - lo) / V, 0, 1) else 0
				if iced > solid then
					-- Winter's ice, solid down to the lake's bed.
					material[u][y][v], occupancy[u][y][v] = Ice, iced
				elseif solid > 0 then
					-- The top two voxels are the surface's material; under that, rock (cuttings
					-- show stone) except under roads, which sit on packed ground.
					local deep = h - hi > V * 1.5
					local fill = if not deep then m elseif m == Enum.Material.Asphalt or m == Enum.Material.Pavement then Enum.Material.Ground elseif m == Enum.Material.Sand then Enum.Material.Sand elseif m == Enum.Material.Sandstone or m == Enum.Material.Limestone or m == Enum.Material.Salt then Enum.Material.Sandstone elseif (m == Enum.Material.Snow or m == Enum.Material.Slate) and not (lo < (beside[(u - 1) * CHUNK + v] or -math.huge)) then m else Enum.Material.Rock
					if quarry[u][v] and (deep or m == Enum.Material.Rock or m == Enum.Material.Slate) then
						fill = MATERIALS[Land.quarryStrata(x0 + (u - 1) * V + V / 2, lo + V / 2, z0 + (v - 1) * V + V / 2)]
					end
					local sheer = h - floor > CLIFF
					if sheer or (season == "winter" and deep) then
						-- (In winter all the rim's rock, not only its sheer faces: the gentler rock at their
						-- foot kept a darker stone, along a zigzag line, Studio 2026-12-26.)
						local cx, cz = x0 + (u - 1) * V + V / 2, z0 + (v - 1) * V + V / 2
						local m2 = math.max(math.abs(cx), math.abs(cz))
						if deep and fill == Enum.Material.Rock and m2 > Land.REACH - Land.RIM and m2 < Land.REACH - 160 and not (lost and valleyAt(cx, cz)) and not from and not (lo < (beside[(u - 1) * CHUNK + v] or -math.huge)) then
							-- (Not under or beside a bored tunnel: its cliff's snow lay all up the inside of
							-- Blackgull's, Studio 2026-12-28.)
							-- The rim's sheer faces on the land's side (the far side faces nothing):
							-- layered, not one plain fill.
							fill = MATERIALS[Land.cliffRock(cx, lo + V / 2, cz, season)]
						elseif sheer and ((deep and fill == Enum.Material.Sandstone) or m == Enum.Material.Sandstone or m == Enum.Material.Limestone or m == Enum.Material.Sand) then
							-- The desert's red cliffs: red stone all down the face. Pale bands of it, laid by
							-- each column's top, showed as rows of yellow dots, and run on across the face as
							-- stair-stepped yellow stripes (Studio, 2026-12-26).
							fill = Enum.Material.Sandstone
						end
					end
					if water and solid < 0.5 then
						-- Mostly lake: water, not a sliver of ground.
						material[u][y][v], occupancy[u][y][v] = Water, 1
					else
						material[u][y][v], occupancy[u][y][v] = fill, solid
					end
				elseif water and lo < WATER then
					local level = math.clamp((WATER - lo) / V, 0, 1)
					material[u][y][v], occupancy[u][y][v] = Water, if hi >= WATER then level else 1
				end
			end
		end
	end
	local region = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x0 + CHUNK * V, y1, z0 + CHUNK * V))
	terrain:WriteVoxels(region, V, material, occupancy)
	if nearLab then
		labRock(terrain, x0, z0)
	end
end

-- The bridge over the lake: a straight deck along the loop, with pale walkways beside it at the
-- same top (not on it), red railings, pillars down into the lake, and two red towers with cables.
local function bridge(parent: Instance)
	local b = Land.BRIDGE
	local m = Instance.new("Model")
	m.Name = "Bridge"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local RED = Color3.fromHex("#c62828")
	local function part(name: string, size: Vector3, at: Vector3, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.Position = at
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanTouch = false
		p.Parent = m
		return p
	end
	local top = -0.6 + Land.DECK
	local length = b.z1 - b.z0
	local mid = (b.z0 + b.z1) / 2
	part("Road", Vector3.new(Land.ROAD_HALF * 2, 2, length), Vector3.new(b.x, top - 1, mid), Color3.fromHex("#8a9097"))
	for _, side in { -1, 1 } do
		local walkX = b.x + side * (Land.ROAD_HALF + 2)
		part("Walk", Vector3.new(4, 2, length), Vector3.new(walkX, top - 1, mid), Color3.fromHex("#d6d2c8"), Enum.Material.Pavement)
		-- Railings: a top rail on posts.
		local railX = b.x + side * (Land.ROAD_HALF + 4.5)
		-- (The west rail opens onto the fishing deck: shared/Fishing.DECK, shared/FishingDeck.)
		local runs = { { b.z0, b.z1 } }
		if side == -1 then
			local D = Fishing.DECK
			runs = { { b.z0, D.z - D.gap / 2 }, { D.z + D.gap / 2, b.z1 } }
		end
		for _, run in runs do
			local len, at = run[2] - run[1], (run[1] + run[2]) / 2
			part("Rail", Vector3.new(1, 1, len), Vector3.new(railX, top + 4, at), RED)
			part("Rail", Vector3.new(1, 0.6, len), Vector3.new(railX, top + 2, at), RED).CanCollide = false
		end
		local z = b.z0 + 8
		while z < b.z1 do
			part("Post", Vector3.new(1, 4.5, 1), Vector3.new(railX, top + 2.25, z), RED).CanCollide = false
			z += 16
		end
	end
	-- Pillars, in pairs, down into the lake bed.
	local z = b.z0 + 80
	while z < b.z1 - 40 do
		for _, side in { -1, 1 } do
			local p = part("Pillar", Vector3.new(50, 7, 7), Vector3.new(b.x + side * 9, top - 2 - 25, z) , Color3.fromHex("#b0aaa0"), Enum.Material.Concrete)
			p.Shape = Enum.PartType.Cylinder
			p.CFrame = CFrame.new(p.Position) * CFrame.Angles(0, 0, math.pi / 2)
		end
		part("Beam", Vector3.new(Land.ROAD_HALF * 2 + 8, 2.5, 6), Vector3.new(b.x, top - 3.25, z), Color3.fromHex("#b0aaa0"), Enum.Material.Concrete)
		z += 128
	end
	-- Two towers astride the road, with cables down to the deck either side of each.
	local TOWER = 78
	for _, tz in { mid - 230, mid + 230 } do
		for _, side in { -1, 1 } do
			local tx = b.x + side * (Land.ROAD_HALF + 7)
			part("Tower", Vector3.new(5, TOWER, 5), Vector3.new(tx, top + TOWER / 2 - 2, tz), RED)
			for _, dir in { -1, 1 } do
				for k = 1, 3 do
					-- Its foot is held by a steel bracket out from the deck's edge (it used to end in
					-- the air, over the water outside the rail).
					local fz = tz + dir * (40 + k * 45)
					local foot = Vector3.new(tx, top + 0.2, fz)
					local edge = Land.ROAD_HALF + 4 -- the walkway's
					local reach = Land.ROAD_HALF + 7 + 1 - edge
					part("CableArm", Vector3.new(reach, 1.2, 2.4), Vector3.new(b.x + side * (edge + reach / 2), top - 0.9, fz), RED).CanCollide = false
					part("CableSocket", Vector3.new(1.3, 1.6, 1.8), Vector3.new(tx, top + 0.5, fz), Color3.fromHex("#8b1a1a")).CanCollide = false
					local head = Vector3.new(tx, top + TOWER - 8 - k * 4, tz)
					local cable = part("Cable", Vector3.new(0.6, 0.6, (head - foot).Magnitude), (head + foot) / 2, Color3.fromHex("#eeeeee"))
					cable.CFrame = CFrame.lookAt((head + foot) / 2, head)
					cable.CanCollide = false
					cable.CanQuery = false
				end
			end
		end
		part("Crossbeam", Vector3.new(Land.ROAD_HALF * 2 + 19, 4, 5), Vector3.new(b.x, top + TOWER - 6, tz), RED)
		part("Crossbeam", Vector3.new(Land.ROAD_HALF * 2 + 19, 3, 4), Vector3.new(b.x, top + TOWER - 26, tz), RED)
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = d.Name == "Tower" or d.Name == "Road"
		end
	end
	m.Parent = parent
	return m
end

-- The Old Velora Road's dressing and the Hollow Peak Tunnel's lining (shared/OldRoad): parts,
-- built once (Terrain carries the road itself, and its bore is carved in chunk above). Streamed
-- like the rest of the world; the lining, walkways, headwalls, gates, rails, poles and boulders
-- are solid, the trimmings not.
local function oldRoad(parent: Instance, season: string?)
	local Old = require(Shared:WaitForChild("OldRoad")) :: any
	local m = Instance.new("Model")
	m.Name = "OldRoad"
	for _, p in Old.pieces(season) do
		local part: BasePart
		if p.s == "Wedge" then
			part = Instance.new("WedgePart")
		else
			local q = Instance.new("Part")
			if p.s == "Cylinder" then
				q.Shape = Enum.PartType.Cylinder
			elseif p.s == "Ball" then
				-- (A boulder: a squashed sphere.)
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = q
			end
			part = q
		end
		part.Name = p.n
		part.Anchored = true
		part.Size = Vector3.new(p.w, p.h, p.d)
		local r = p.r
		part.CFrame = CFrame.new(p.x, p.y, p.z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])
		part.Color = Color3.fromHex(p.c)
		local ok, mat = pcall(function()
			return (Enum.Material :: any)[p.m]
		end)
		part.Material = if ok and mat then mat else Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanCollide = p.solid == true
		part.CanQuery = p.solid == true
		part.CanTouch = false
		if p.road then
			part:SetAttribute(RoadLook.ATTR, true)
		end
		-- (The lining and headwalls shade; small things don't.)
		part.CastShadow = p.solid == true and p.w * p.h * p.d > 200
		if p.t then
			part.Transparency = p.t
		end
		if p.text then
			local gui = Instance.new("SurfaceGui")
			gui.Face = (Enum.NormalId :: any)[p.textFace or "Front"]
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 20
			gui.LightInfluence = 1
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Text = p.text
			label.TextScaled = true
			label.TextColor3 = Color3.fromHex(p.tc or "#ffffff")
			label.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
			-- A clear margin round the words, and their capitals in the middle (shared/SignText).
			local fw, fh = Old.face(p)
			local px, py = SignText.inset(fw * 20, fh * 20)
			local pad = Instance.new("UIPadding")
			pad.PaddingTop = UDim.new(0, py)
			pad.PaddingBottom = UDim.new(0, py)
			pad.PaddingLeft = UDim.new(0, px)
			pad.PaddingRight = UDim.new(0, px)
			pad.Parent = label
			SignText.mark(label, "LuckiestGuy")
			label.Parent = gui
			gui.Parent = part
		end
		if p.wire then
			-- A telephone wire: one smooth Beam from this anchor to the next pole (shared/Wires).
			part.CanCollide = false
			part.CanQuery = false
			Wires.hang(part, part.Position, Vector3.new(p.wire.x, p.wire.y, p.wire.z), p.wire.sag)
		end
		if p.light then
			local l = Instance.new("PointLight")
			l.Range = p.light.range
			l.Brightness = p.light.brightness
			l.Color = Color3.fromHex(p.light.colour)
			l.Shadows = false
			l.Parent = part
		end
		part.Parent = m
	end
	m.Parent = parent
	return m
end

-- The trees: the towns' own pine and oak (Shared.Models), scaled up, in streamed groups of
-- 600 studs square (winter's oaks are bare trees of their own, shared/Nature). Parts the season leaves out (Catalog.SEASON_HIDE, "Hide") are dropped, and in
-- winter the pines wear their snow.
local function trees(parent: Instance, season: string?)
	local Models = Shared:WaitForChild("Models")
	local Builder = require(Models:WaitForChild("Builder")) :: any
	local folder = Instance.new("Folder")
	folder.Name = "Trees"
	folder.Parent = parent
	local groups: { [string]: Model } = {}
	local GROUP = 600
	local names = { pine = "pine@1", oak = "tree@1" }
	-- (Winter's oaks are the bare trees modelled for it, as client/TownTrees'.)
	local Nature = require(Shared:WaitForChild("Nature")) :: any
	local made = 0
	local all = table.clone(Land.trees(season))
	for _, t in Edge.trees(season) do
		table.insert(all, t)
	end
	for _, t in all do
		local x, z, y, kind, scale, turn = t[1], t[2], t[3], t[4], t[5], t[6]
		local bare: Model? = if kind == "oak" and season == "winter" then Builder.build(Nature.tree(math.floor(x * 3 + z * 7))) else nil
		if bare and Builder.boxed(bare) then
			bare:Destroy()
			bare = nil
		end
		local tree = bare or Builder.build(names[kind])
		if not tree then
			continue
		end
		-- Never stand-in boxes for a tree whose meshes didn't load.
		if Builder.boxed(tree) then
			tree:Destroy()
			continue
		end
		if season and not bare then
			for _, d in tree:GetDescendants() do
				local hide = d:GetAttribute("Hide")
				if typeof(hide) == "string" and string.find(hide, season, 1, true) then
					d:Destroy()
				end
			end
			local extra = Builder.build(`season:{names[kind]}:{season}`)
			if extra then
				for _, d in extra:GetChildren() do
					d.Parent = tree
				end
				extra:Destroy()
			end
		end
		for _, d in tree:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanTouch = false
				d.CanQuery = false
				-- Trunks stop cars; the boughs above don't matter.
				d.CanCollide = false
				-- Hundreds of shadows over the hills cost more than they show.
				d.CastShadow = false
			end
		end
		tree:ScaleTo(scale)
		-- A little sunk, so the trunk stands in the slope.
		tree:PivotTo(CFrame.new(x, y - 1.5, z) * CFrame.Angles(0, turn, 0))
		local key = `{x // GROUP},{z // GROUP}`
		local group = groups[key]
		if not group then
			group = Instance.new("Model")
			group.Name = `Trees{key}`
			-- Plugin-only property (a game script errors "lacking capability"), so only try it.
			pcall(function()
				(group :: any).LevelOfDetail = Enum.ModelLevelOfDetail.StreamingMesh
			end)
			group.Parent = folder
			groups[key] = group
		end
		tree.Parent = group
		made += 1
		if made % 40 == 0 then
			task.wait()
		end
	end
end

-- The hidden wall at the foot of the rim's cliffs (shared/Landscape.rimWall): the climb ends where
-- the rock turns sheer, however anyone tries (jumping, cars, flying off ramps). Its inner face lies
-- on the cliff's foot; it stands from well under the ground to far over the peaks.
local function rimWall(parent: Instance)
	local m = Instance.new("Model")
	m.Name = "RimWall"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local THICK, LOW, HIGH = 8, -60, 900
	local walls: { { number } } = Land.rimWall()
	if Valley.OPEN then
		-- (Open at the Vine Gate; the Lost Valley's own wall round its cliffs' foot: shared/LostValley.)
		local rim = walls
		walls = Valley.walls()
		for _, w in rim do
			for _, cut in Valley.opened(w) do
				table.insert(walls, cut)
			end
		end
	end
	if Blackgull.OPEN then
		-- (Open at the old road tunnel in the north cliffs, with walls of its own past it.)
		local rim = walls
		walls = Blackgull.walls()
		for _, w in rim do
			for _, cut in Blackgull.opened(w) do
				table.insert(walls, cut)
			end
		end
	end
	-- (And open at the hidden mouth in the south cliffs.)
	local open: { { number } } = {}
	for _, w in walls do
		for _, cut in Land.labOpened(w) do
			table.insert(open, cut)
		end
	end
	for _, w in open do
		local x0, z0, x1, z1 = w[1], w[2], w[3], w[4]
		local dx, dz = x1 - x0, z1 - z0
		local len = math.sqrt(dx * dx + dz * dz)
		if len < 0.5 then
			continue
		end
		-- Outward (toward the world's edge): across the piece, away from the world's middle.
		local ox, oz = dz / len, -dx / len
		local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
		if ox * mx + oz * mz < 0 then
			ox, oz = -ox, -oz
		end
		local at = Vector3.new(mx + ox * THICK / 2, (LOW + HIGH) / 2, mz + oz * THICK / 2)
		local p = Instance.new("Part")
		p.Name = "Rim"
		p.Anchored = true
		-- (A little longer than its stretch, so the joins close.)
		p.Size = Vector3.new(THICK, HIGH - LOW, len + THICK)
		p.CFrame = CFrame.lookAt(at, at + Vector3.new(dx, 0, dz))
		p.Transparency = 1
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = m
	end
	m.Parent = parent
end

-- The Sundown Badlands' invisible walls (shared/Desert.walls): round the open desert at its cliffs'
-- foot and along the Sundown Gap's canyon. Thin, standing on their line, never in anyone's way.
local function desertWalls(parent: Instance)
	local m = Instance.new("Model")
	m.Name = "DesertWall"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local THICK, LOW, HIGH = 6, -60, 900
	for _, w in Desert.walls() do
		local x0, z0, x1, z1 = w[1], w[2], w[3], w[4]
		local dx, dz = x1 - x0, z1 - z0
		local len = math.sqrt(dx * dx + dz * dz)
		if len < 0.5 then
			continue
		end
		local at = Vector3.new((x0 + x1) / 2, (LOW + HIGH) / 2, (z0 + z1) / 2)
		local p = Instance.new("Part")
		p.Name = "Desert"
		p.Anchored = true
		-- (A little longer than its stretch, so the joins close.)
		p.Size = Vector3.new(THICK, HIGH - LOW, len + THICK)
		p.CFrame = CFrame.lookAt(at, at + Vector3.new(dx, 0, dz))
		p.Transparency = 1
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = m
	end
	m.Parent = parent
end

-- Snowcrest Peaks' invisible walls (shared/Snowcrest.walls): round the valley at its mountains' foot
-- and along Whitepine Pass's gorge, the same way.
local function snowcrestWalls(parent: Instance)
	local m = Instance.new("Model")
	m.Name = "SnowcrestWall"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local THICK, LOW, HIGH = 6, -60, 900
	for _, w in Snowcrest.walls() do
		local x0, z0, x1, z1 = w[1], w[2], w[3], w[4]
		local dx, dz = x1 - x0, z1 - z0
		local len = math.sqrt(dx * dx + dz * dz)
		if len < 0.5 then
			continue
		end
		local at = Vector3.new((x0 + x1) / 2, (LOW + HIGH) / 2, (z0 + z1) / 2)
		local p = Instance.new("Part")
		p.Name = "Snowcrest"
		p.Anchored = true
		-- (A little longer than its stretch, so the joins close.)
		p.Size = Vector3.new(THICK, HIGH - LOW, len + THICK)
		p.CFrame = CFrame.lookAt(at, at + Vector3.new(dx, 0, dz))
		p.Transparency = 1
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = m
	end
	m.Parent = parent
end

-- Where players are (their characters, or a part they stream round), for the build order.
local RESORT = 0.5 -- seconds between re-sorts of the chunks still to build
local FOCUS_REACH = 2400 -- studs round a player that are built before the rest
local NEAR = 900 -- studs round a player whose land must be in before LandNear
local function focuses(players: { Player }?): { Vector3 }
	local spots = {}
	for _, player in players or Players:GetPlayers() do
		local focus = player.ReplicationFocus
		if focus and focus:IsA("BasePart") then
			table.insert(spots, focus.Position)
		end
		local character = player.Character
		local root = character and character.PrimaryPart
		if root then
			table.insert(spots, root.Position)
		end
	end
	return spots
end

-- The chunks still to build while Landscape.build runs (nil before it starts and once it's done),
-- for Landscape.prepare.
local pending: { { number } }? = nil
local building: { terrain: Terrain, season: string? }? = nil

-- Builds the ground round pos (within reach studs, default 640) now, if it isn't in yet: before a
-- player is moved there (the Warp menu's places and secrets, their friends). Yields while it builds.
-- Terrain that Roblox streams to a player as empty and that is filled only once they're there can
-- come up invisible on their screen though solid (seen in Studio, 2026-12-21: no ground round the
-- Hollow Peak Tunnel after a warp there in a new server's first two minutes); built first, it
-- streams to them whole.
function Landscape.prepare(pos: Vector3, reach: number?)
	local list, b = pending, building
	if not list or not b then
		return
	end
	local R = reach or 640
	local S = CHUNK * V
	local near = {}
	for _, c in list do
		if not c[6] then
			local d = math.max(math.abs(c[1] + S / 2 - pos.X), math.abs(c[2] + S / 2 - pos.Z))
			if d < R + S / 2 then
				table.insert(near, { c, d })
			end
		end
	end
	table.sort(near, function(a, x)
		return a[2] < x[2]
	end)
	local budget = os.clock()
	for _, e in near do
		local c = e[1]
		if not c[6] then
			-- (Marked first: the main build skips it.)
			c[6] = 1
			chunk(b.terrain, c[1], c[2], b.season)
		end
		if os.clock() - budget > 0.012 then
			RunService.Heartbeat:Wait()
			budget = os.clock()
		end
	end
end

-- Builds the countryside into workspace (Terrain) and parent (the bridge and trees), in the
-- background. meadow: the towns' meadow colour; season: Catalog.SEASON; meshes: waits till the
-- mesh packs are in (the trees are built from them).
function Landscape.build(parent: Instance, meadow: Color3, season: string?, meshes: (() -> ())?)
	local terrain = workspace.Terrain
	colours(terrain, meadow, season)
	local folder = Instance.new("Folder")
	folder.Name = "Landscape"
	folder.Parent = parent
	bridge(folder)
	FishingDeck.build(folder, season)
	FishingDeck.buildSeaport(folder)
	FishingDeck.buildSnapper(folder)
	FishingDeck.buildBoard(folder)
	FishingDeck.buildFrostfall(folder)
	rimWall(folder)
	desertWalls(folder)
	snowcrestWalls(folder)
	oldRoad(folder, season)
	task.spawn(function()
		local started = os.clock()
		local R = Land.REACH
		local lo = math.floor(-R / (CHUNK * V)) * CHUNK * V
		local hi = math.ceil(R / (CHUNK * V)) * CHUNK * V
		local inner = Land.INNER - CHUNK * V
		-- Nearest the ring road first (the countryside, then the farmland out to the edge), so the
		-- land players reach first is there first. Chunks wholly inside the ring road have nothing.
		local chunks: { { number } } = {}
		local x = lo
		while x < hi do
			local z = lo
			while z < hi do
				local out = math.max(math.min(math.abs(x), math.abs(x + CHUNK * V)), math.min(math.abs(z), math.abs(z + CHUNK * V)))
				if math.max(math.abs(x), math.abs(x + CHUNK * V)) > inner or math.max(math.abs(z), math.abs(z + CHUNK * V)) > inner then
					table.insert(chunks, { x, z, out })
				end
				z += CHUNK * V
			end
			x += CHUNK * V
		end
		table.sort(chunks, function(a, b)
			return a[3] < b[3]
		end)
		-- Then Velora City's outskirts past the world's edge (shared/MetroEdge), last: only seen
		-- from the city and its highway, the far end of the world.
		do
			local B = Edge.BOX
			local xs, zs = {}, {}
			for _, c in { { B.u0 - Edge.OUT, B.v0 - Edge.OUT }, { B.u1 + Edge.OUT, B.v0 - Edge.OUT }, { B.u0 - Edge.OUT, B.v1 + Edge.OUT }, { B.u1 + Edge.OUT, B.v1 + Edge.OUT } } do
				local wx, wz = Metro.toWorld(c[1], c[2])
				table.insert(xs, wx)
				table.insert(zs, wz)
			end
			local S = CHUNK * V
			local function inBox(px: number, pz: number): boolean
				return Edge.boxDist(Metro.toCity(px, pz)) <= 0
			end
			local ex = math.floor(math.min(table.unpack(xs)) / S) * S
			while ex < math.max(table.unpack(xs)) do
				local ez = math.floor(math.min(table.unpack(zs)) / S) * S
				while ez < math.max(table.unpack(zs)) do
					-- (Not the world's own chunks, listed above; not wholly inside the city.)
					local mine = ex < lo or ex >= hi or ez < lo or ez >= hi
					local cx, cz = ex + S / 2, ez + S / 2
					if mine and Edge.near(cx, cz, S) and not (inBox(ex, ez) and inBox(ex + S, ez) and inBox(ex, ez + S) and inBox(ex + S, ez + S)) then
						table.insert(chunks, { ex, ez, math.huge })
					end
					ez += S
				end
				ex += S
			end
		end
		-- And the Sundown Badlands past the +x/+z corner (shared/Desert), after them.
		do
			local B = Desert.BOX
			local xs, zs = {}, {}
			for _, c in { { B.u0, B.v0 }, { B.u1, B.v0 }, { B.u0, B.v1 }, { B.u1, B.v1 } } do
				local wx, wz = Desert.toWorld(c[1], c[2])
				table.insert(xs, wx)
				table.insert(zs, wz)
			end
			local S = CHUNK * V
			local ex = math.floor(math.min(table.unpack(xs)) / S) * S
			while ex < math.max(table.unpack(xs)) do
				local ez = math.floor(math.min(table.unpack(zs)) / S) * S
				while ez < math.max(table.unpack(zs)) do
					-- (Not the world's own chunks, listed above.)
					local mine = ex < lo or ex >= hi or ez < lo or ez >= hi
					if mine and Desert.near(ex + S / 2, ez + S / 2, S) then
						-- (Nearest the canyon's mouth first.)
						local u, v = Desert.frame(ex + S / 2, ez + S / 2)
						table.insert(chunks, { ex, ez, 1e9 + math.abs(u) + v })
					end
					ez += S
				end
				ex += S
			end
			-- And Snowcrest Peaks past the +x/-z corner (shared/Snowcrest), after the desert's.
			local SB = Snowcrest.BOX
			local sxs, szs = {}, {}
			for _, c in { { SB.u0, SB.v0 }, { SB.u1, SB.v0 }, { SB.u0, SB.v1 }, { SB.u1, SB.v1 } } do
				local wx, wz = Snowcrest.toWorld(c[1], c[2])
				table.insert(sxs, wx)
				table.insert(szs, wz)
			end
			local sx = math.floor(math.min(table.unpack(sxs)) / S) * S
			while sx < math.max(table.unpack(sxs)) do
				local sz = math.floor(math.min(table.unpack(szs)) / S) * S
				while sz < math.max(table.unpack(szs)) do
					local mine = sx < lo or sx >= hi or sz < lo or sz >= hi
					if mine and Snowcrest.near(sx + S / 2, sz + S / 2, S) then
						-- (Nearest the gorge's mouth first.)
						local u, v = Snowcrest.frame(sx + S / 2, sz + S / 2)
						table.insert(chunks, { sx, sz, 2e9 + math.abs(u) + v })
					end
					sz += S
				end
				sx += S
			end
			-- And the Lost Valley behind the -x/+z corner (shared/LostValley), last of all.
			if Valley.OPEN then
				local W = Valley.R + Valley.OUT + 120
				local vx = math.floor((Valley.X - W) / S) * S
				while vx < Valley.X + W do
					local vz = math.floor((Valley.Z - W) / S) * S
					while vz < Valley.Z + W do
						local mine = vx < lo or vx >= hi or vz < lo or vz >= hi
						if mine and Valley.near(vx + S / 2, vz + S / 2, S * 0.75) then
							-- (Nearest the ledge first.)
							table.insert(chunks, { vx, vz, 3e9 + math.abs(vx + S / 2 - Valley.LEDGE.x) + math.abs(vz + S / 2 - Valley.LEDGE.z) })
						end
						vz += S
					end
					vx += S
				end
			end
			-- And Blackgull out behind the -z cliffs (shared/Blackgull), after it: from the landing out.
			if Blackgull.OPEN then
				local W = Blackgull.REACH + 130
				local gx = math.floor((Blackgull.X - W) / S) * S
				while gx < Blackgull.X + W do
					local gz = math.floor((Blackgull.Z - W) / S) * S
					while gz < lo do
						if gx >= lo and gx < hi and Blackgull.near(gx + S / 2, gz + S / 2, S * 0.75) then
							table.insert(chunks, { gx, gz, 4e9 + math.abs(gz - Blackgull.LANDING.z) + math.abs(gx - Blackgull.X) })
						end
						gz += S
					end
					gx += S
				end
			end
			table.sort(chunks, function(a, b)
				return a[3] < b[3]
			end)
		end
		-- The order above is for an empty server. Once players are in, the chunks nearest any of
		-- them go first (re-sorted every RESORT seconds), so the land round a player fills in within
		-- seconds, not after the whole world. The list is kept back to front: next is the last.
		for i, c in chunks do
			c[4] = i
		end
		local order = table.clone(chunks)
		pending, building = chunks, { terrain = terrain, season = season }
		local function resort()
			local spots = focuses()
			local S = CHUNK * V
			for _, c in order do
				local cx, cz = c[1] + S / 2, c[2] + S / 2
				local near = math.huge
				for _, p in spots do
					near = math.min(near, math.max(math.abs(cx - p.X), math.abs(cz - p.Z)))
				end
				-- Players' surroundings first (by distance), then the rest in the empty-server order.
				c[5] = if near < FOCUS_REACH then near else FOCUS_REACH + c[4]
			end
			table.sort(order, function(a, b)
				return a[5] > b[5]
			end)
			-- Each player's LandNear: no chunk left to build within NEAR of them (client/LandHint
			-- shows "building the world" till then).
			for _, player in Players:GetPlayers() do
				local mine = focuses({ player })
				if #mine == 0 then
					continue
				end
				local done = true
				for _, c in order do
					if c[6] then
						continue
					end
					local cx, cz = c[1] + S / 2, c[2] + S / 2
					for _, p in mine do
						if math.max(math.abs(cx - p.X), math.abs(cz - p.Z)) < NEAR then
							done = false
							break
						end
					end
					if not done then
						break
					end
				end
				player:SetAttribute("LandNear", done)
			end
		end
		resort()
		local sorted = os.clock()
		local budget = os.clock()
		while #order > 0 do
			local c = table.remove(order) :: { number }
			if c[6] then
				-- (Built already, by Landscape.prepare.)
				continue
			end
			c[6] = 1
			chunk(terrain, c[1], c[2], season)
			-- A slice of the server's time each frame, no more.
			if os.clock() - budget > 0.012 then
				RunService.Heartbeat:Wait()
				budget = os.clock()
				if budget - sorted > RESORT then
					resort()
					sorted = os.clock()
					budget = sorted
				end
			end
		end
		pending, building = nil, nil
		for _, player in Players:GetPlayers() do
			player:SetAttribute("LandNear", true)
		end
		folder:SetAttribute("TerrainSeconds", math.floor((os.clock() - started) * 10) / 10)
		if meshes then
			meshes()
		end
		trees(folder, season)
		folder:SetAttribute("Ready", true)
	end)
	return folder
end

return Landscape
