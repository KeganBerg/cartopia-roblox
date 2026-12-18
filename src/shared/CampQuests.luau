--!strict
-- The everyday Side Quests out at the cliff camps (Kegan's approved plan, 2026-12-18: "quests
-- galore", at the usual pay). Where their people stand and where each stop is, worked out from the
-- camps themselves (shared/Landscape.CAMPS, shared/FarmProps.camp) and the land round them, so they
-- move with it. Plain arithmetic: shared/SideQuests makes the quests from these, shared/QuestProps
-- puts the people and things at them, and tests/campquests checks every spot.
--
--   CampQuests.hikers()  Ranger Dale at Ironcrag Ranger Station, three lost hikers out in the land
--                        round it, and where each waits once you've brought them in
--   CampQuests.birds()   Professor Wren at Eagle Rock Lookout, the golden eagle seen from the
--                        tower's catwalk, and three rare birds round the lake's shore
--   CampQuests.survey()  Dr. Orla Venn at Stargazer Point, by the telescope, and the comets she's
--                        after, one a night
--   CampQuests.errands() Old Silas's errands from the quarry: his post at a Highvale hotel, lamp oil
--                        at a farm, and Gran Otto's pie
--
-- A camp's frame: u along the cliff (ax, az), v in toward it (ox, oz), from the pad's middle at the
-- pad's height. A spot: { x, y (the ground's top), z, yaw (the way a person there faces), u?, v? }.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	return if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
		else (require :: any)("./" .. name)
end
local Landscape = shared("Landscape")
local FarmProps = shared("FarmProps")
local Businesses = shared("Businesses")

local CampQuests = {}

export type Spot = { x: number, y: number, z: number, yaw: number, u: number?, v: number? }

function CampQuests.camp(kind: string): any
	for _, c in Landscape.CAMPS do
		if c.kind == kind then
			return c
		end
	end
	error(`no camp {kind}`)
end

-- A point of a camp's frame in the world, and back.
function CampQuests.point(c: any, u: number, v: number): (number, number)
	return c.x + c.ax * u + c.ox * v, c.z + c.az * u + c.oz * v
end
function CampQuests.toCamp(c: any, x: number, z: number): (number, number)
	local dx, dz = x - c.x, z - c.z
	return dx * c.ax + dz * c.az, dx * c.ox + dz * c.oz
end

-- Whether (u, v) on a camp's pad is r clear of the camp's own things (on the ground: under 12 up).
local campPieces: { [string]: { any } } = {}
function CampQuests.campClear(c: any, u: number, v: number, r: number): boolean
	local list = campPieces[c.kind]
	if not list then
		list = FarmProps.camp(c.kind, c.name, c.seed, "summer")
		campPieces[c.kind] = list
	end
	for _, p in list do
		local hw, hd = (p.w or 0) / 2 + r, (p.d or 0) / 2 + r
		if math.abs((p.u or 0) - u) < hw and math.abs((p.v or 0) - v) < hd and (p.y or 0) < 12 then
			return false
		end
	end
	return true
end

-- The countryside's trees (shared/Landscape.trees) and the farmland's (shared/FarmProps.cell: the
-- oaks and bushes it scatters), by cell, for wildClear.
local treeCells: { [number]: { { number } } }? = nil
local TREE_CELL = 100
local function treesNear(x: number, z: number): { { number } }
	if not treeCells then
		local cells: { [number]: { { number } } } = {}
		for _, t in Landscape.trees("summer") do
			local k = math.floor(t[1] / TREE_CELL) * 4096 + math.floor(t[2] / TREE_CELL)
			cells[k] = cells[k] or {}
			table.insert(cells[k], { t[1], t[2], 3 + (t[5] or 1) * 2 })
		end
		treeCells = cells
	end
	local cells = treeCells :: { [number]: { { number } } }
	local out = {}
	local cx, cz = math.floor(x / TREE_CELL), math.floor(z / TREE_CELL)
	for ix = cx - 1, cx + 1 do
		for iz = cz - 1, cz + 1 do
			for _, t in (cells[ix * 4096 + iz] or {}) :: { { number } } do
				table.insert(out, t)
			end
		end
	end
	return out
end
local farmCells: { [number]: { any } } = {}
local function farmNear(x: number, z: number): { any }
	local C = FarmProps.CELL
	local out = {}
	local cx, cz = math.floor(x / C), math.floor(z / C)
	for ix = cx - 1, cx + 1 do
		for iz = cz - 1, cz + 1 do
			local k = ix * 4096 + iz
			if not farmCells[k] then
				local list = {}
				for _, p in (FarmProps.cell(Landscape, ix, iz, "summer")) do
					-- (What stands: not the crops' rows or the grass.)
					if (p.y or 0) < 20 and math.max(p.w or 0, p.d or 0) < 40 then
						table.insert(list, p)
					end
				end
				farmCells[k] = list
			end
			for _, p in farmCells[k] do
				table.insert(out, p)
			end
		end
	end
	return out
end

-- Whether (x, z) out in the countryside or the farmland is r clear: off the roads, the camps' tracks
-- and pads, farm yards, water and the rim's rock, and clear of trees and bushes.
function CampQuests.wildClear(x: number, z: number, r: number): boolean
	local m = math.max(math.abs(x), math.abs(z))
	if m < Landscape.INNER + 90 or m > Landscape.REACH - 60 or Landscape.cityDistance(x, z) < 60 then
		return false
	end
	if Landscape.inRock(x, z, 8 + r) or Landscape.clearing(x, z, 20) or Landscape.underBridge(x, z) then
		return false
	end
	local s = Landscape.sample(x, z)
	if s.road < 26 + r or (s.yard or 1000) < 14 + r or s.lake < 1.15 then
		return false
	end
	if Landscape.camp(x, z) < 8 + r or Landscape.campTrack(x, z) < Landscape.TRACK_HALF + 4 + r then
		return false
	end
	for _, t in treesNear(x, z) do
		if (t[1] - x) ^ 2 + (t[2] - z) ^ 2 < (t[3] + r) ^ 2 then
			return false
		end
	end
	for _, p in farmNear(x, z) do
		local reach = math.max(p.w or 0, p.d or 0) / 2 + r + 1
		if ((p.u or 0) - x) ^ 2 + ((p.v or 0) - z) ^ 2 < reach * reach then
			return false
		end
	end
	-- (Not on a steep slope: the ground within r no more than 3 off.)
	for _, d in { { r, 0 }, { -r, 0 }, { 0, r }, { 0, -r } } do
		if math.abs(Landscape.sample(x + d[1], z + d[2]).h - s.h) > 3 then
			return false
		end
	end
	return true
end

-- The nearest r-clear spot to (x, z) (rings out every 6 studs), as a spot facing yaw.
function CampQuests.wild(x: number, z: number, r: number, yaw: number): Spot
	for ring = 0, 30 do
		local n = if ring == 0 then 1 else ring * 6
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2
			local px, pz = x + math.sin(a) * ring * 6, z + math.cos(a) * ring * 6
			if CampQuests.wildClear(px, pz, r) then
				return { x = px, y = Landscape.sample(px, pz).h, z = pz, yaw = yaw }
			end
		end
	end
	error(`no clear spot near {x}, {z}`)
end

-- A spot on a camp's pad (its things' level), facing out of the camp toward the farmland: the
-- nearest to (u, v) clear of the camp's things by 3 (rings out every 2 studs).
local function onPad(c: any, u: number, v: number): Spot
	for ring = 0, 12 do
		local n = if ring == 0 then 1 else ring * 6
		local found = false
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2
			local pu, pv = u + math.sin(a) * ring * 2, v + math.cos(a) * ring * 2
			if CampQuests.campClear(c, pu, pv, 3) then
				u, v, found = pu, pv, true
				break
			end
		end
		if found then
			break
		end
	end
	local x, z = CampQuests.point(c, u, v)
	return { x = x, y = c.y, z = z, yaw = math.atan2(-c.ox, -c.oz), u = u, v = v }
end
CampQuests.onPad = onPad

-- ---- Lost Hikers ------------------------------------------------------------------------------
-- Ranger Dale on the station's porch side; three hikers lost out in the land round the camp (each
-- facing back toward the station); where each waits by the station once they're in.
CampQuests.HIKERS = {
	{ name = "Bea", u = -240, v = -170, scene = "tent" },
	{ name = "Marco", u = 270, v = -150, scene = "rock" },
	{ name = "Juniper", u = 30, v = -420, scene = "fire" },
}
local hikersCache: any = nil
function CampQuests.hikers(): any
	if hikersCache then
		return hikersCache
	end
	local c = CampQuests.camp("ranger")
	local dale = onPad(c, -20, -6)
	local lost = {}
	for k, h in CampQuests.HIKERS do
		local x, z = CampQuests.point(c, h.u, h.v)
		local s = CampQuests.wild(x, z, 9, 0)
		s.yaw = math.atan2(c.x - s.x, c.z - s.z)
		table.insert(lost, s)
	end
	-- (Back at the station: by the cabin's front, either side of Dale.)
	local home = { onPad(c, -32, -4), onPad(c, -8, -14), onPad(c, -30, -16) }
	hikersCache = { camp = c, dale = dale, lost = lost, home = home }
	return hikersCache
end

-- ---- Birdwatch --------------------------------------------------------------------------------
-- Professor Wren at the lookout tower's foot. The golden eagle sits on a dead pine back by the
-- cliff, seen from the tower's back catwalk (FarmProps' lookout: cab deck at TOWER_TOP, its middle
-- TOWER_V in); then three birds round the lake's west and south shore.
CampQuests.TOWER_V, CampQuests.TOWER_TOP = 22, 34
CampQuests.SNAG = { u = 26, v = 48, h = 30 }
CampQuests.BIRDS = {
	{ name = "Golden Eagle" },
	{ name = "Great Blue Heron", angle = 165 },
	{ name = "Kingfisher", angle = 200 },
	{ name = "Snowy Owl", angle = 236 },
}
local birdsCache: any = nil
function CampQuests.birds(): any
	if birdsCache then
		return birdsCache
	end
	local c = CampQuests.camp("lookout")
	local wren = onPad(c, 14, -14)
	-- The catwalk at the tower's back, looking at the snag.
	local cx, cz = CampQuests.point(c, 0, CampQuests.TOWER_V + 6.8)
	local catwalk = { x = cx, y = c.y + CampQuests.TOWER_TOP, z = cz, yaw = 0 }
	local sx, sz = CampQuests.point(c, CampQuests.SNAG.u, CampQuests.SNAG.v)
	local snag = { x = sx, y = Landscape.sample(sx, sz).h, z = sz, yaw = math.atan2(cx - sx, cz - sz) }
	-- Round the lake: out from its middle at each angle to its shore, 10 on.
	local shore = {}
	local LX, LZ = Landscape.LAKE.x, Landscape.LAKE.z
	for k = 2, #CampQuests.BIRDS do
		local a = math.rad(CampQuests.BIRDS[k].angle :: number)
		-- (The bird stands at the water's edge, looking out over it: the first clear ground out from
		-- the shore along the way, or a little either side.)
		local s: Spot? = nil
		for _, turn in { 0, 3, -3, 6, -6, 9, -9, 12, -12 } do
			local b = a + math.rad(turn)
			local bx, bz = math.cos(b), math.sin(b)
			local e = 100
			while Landscape.lakeQ(LX + bx * e, LZ + bz * e) < 1 do
				e += 2
			end
			for out = 8, 30, 2 do
				local x, z = LX + bx * (e + out), LZ + bz * (e + out)
				if CampQuests.wildClear(x, z, 6) then
					s = { x = x, y = Landscape.sample(x, z).h, z = z, yaw = math.atan2(-bx, -bz) }
					break
				end
			end
			if s then
				break
			end
		end
		assert(s, `no clear shore for bird {k}`)
		table.insert(shore, s)
	end
	birdsCache = { camp = c, wren = wren, catwalk = catwalk, snag = snag, shore = shore }
	return birdsCache
end

-- ---- Night Sky Survey -------------------------------------------------------------------------
-- Dr. Orla Venn by Stargazer Point's telescope (FarmProps' stargazer: at TELESCOPE in the camp's
-- frame); each comet hangs in the sky the way the telescope points (in, toward the cliff, and up).
CampQuests.TELESCOPE = { u = 16, v = 10 }
CampQuests.COMETS = {
	{ name = "Comet Venn", u = -260, up = 330, v = 420, tail = "#80deea" },
	{ name = "Comet Halberd", u = 120, up = 300, v = 460, tail = "#b39ddb" },
	{ name = "the Great Comet", u = 20, up = 360, v = 400, tail = "#fff59d" },
}
local surveyCache: any = nil
function CampQuests.survey(): any
	if surveyCache then
		return surveyCache
	end
	local c = CampQuests.camp("stargazer")
	local t = CampQuests.TELESCOPE
	local scope = onPad(c, t.u, t.v)
	local orla = onPad(c, t.u + 9, t.v - 8)
	surveyCache = { camp = c, orla = orla, scope = scope }
	return surveyCache
end

-- ---- Silas's Errands --------------------------------------------------------------------------
-- His post, kept at a Highvale hotel's front desk (the clerk waits out front with it); lamp oil, a
-- can left by a farm's gate for him; and a pie from Gran Otto (shared/SideQuests: her farm, by her).
local errandsCache: any = nil
function CampQuests.errands(): any
	if errandsCache then
		return errandsCache
	end
	local hotel: any = nil
	for _, b in Businesses.all() do
		if b.kind == "hotel" and string.sub(b.key, 1, 2) == "h:" and (hotel == nil or b.key < hotel.key) then
			hotel = b
		end
	end
	-- (Highvale's shops face out: the clerk stands out front, to the side of the door.)
	local ox, oz = math.sin(hotel.yaw), math.cos(hotel.yaw)
	local clerk = { x = hotel.x + ox * 5 + oz * 7, y = hotel.y, z = hotel.z + oz * 5 - ox * 7, yaw = hotel.yaw, name = hotel.name }
	errandsCache = { hotel = hotel, clerk = clerk }
	return errandsCache
end

return CampQuests
