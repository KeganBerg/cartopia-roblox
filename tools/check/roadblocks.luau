--!nocheck
-- Drives a car's outline along every connecting road in the shared world and lists whatever is in
-- its way (Kegan, 2026-12-28: "Polish cross POI roads between cities, towns and spots on the map for
-- blockages or bugs"):
--
--   lune run tools/check/roadblocks.luau build/place.rbxl
--
-- JSON=path writes the hits there (and beside it the solid floors near the roads, for
-- tools/check/roadfloors.luau), SEGS=path the roads as { x0, y0, z0, x1, y1, z1, half, name }, and
-- ONLY="farms trees" runs just those sources. tools/check/roadblocks.mjs runs it all, side by side,
-- and says what's wrong. Not covered: Velora's service buildings (they wait for their meshes), Car
-- Soccer and the Arena's treats, none of them by a road here.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("../emulate/roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
pcall(roblox.implementProperty, "BasePart", "Position", function(self)
	return self.CFrame.Position
end, function(self, v)
	self.CFrame = self.CFrame.Rotation + v
end)
math.randomseed(1)
_G.serverTimeNow = function()
	return 1000
end
_G.emuPartNames = true
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SEASON = process.env.SEASON or "winter"
local function S(name)
	return emu.require(RS.Shared[name])
end
do
	local players = game:GetService("Players")
	local me = Instance.new("Player")
	me.Name, me.UserId = "Player1", 1
	players.LocalPlayer = me
	me.Parent = players
	local r = Instance.new("Folder")
	r.Name = "Cartopia"
	r.Parent = RS
end
local Land, Metro, Edge, Island = S("Landscape"), S("Metro"), S("MetroEdge"), S("Island")
local SINK = S("FarmProps").SINK
local Route = S("WorldRoute")

-- ---- The roads: straight pieces { ax, ay, az, bx, by, bz, half, name } -------------------------
local segs = {}
local function road(name, half, pts)
	for k = 2, #pts do
		local a, b = pts[k - 1], pts[k]
		table.insert(segs, { a[1], a[2], a[3], b[1], b[2], b[3], half, name })
	end
end
do
	local N = Route.net()
	for _, s in N.segs do
		local a, b = s[1], s[2]
		local x, z = (N.x[a] + N.x[b]) / 2, (N.z[a] + N.z[b]) / 2
		local m = math.max(math.abs(x), math.abs(z))
		-- (The shack's lantern track: a narrow one, over the land as it lies between its points. Below.)
		if Land.shackTrack(N.x[a], N.z[a]) < 0.1 and Land.shackTrack(N.x[b], N.z[b]) < 0.1 then
			continue
		end
		local name, half = "country", 13
		if m < Land.INNER then
			name, half = "grid", 19
			local d = math.sqrt((N.x[a] - N.x[b]) ^ 2 + (N.z[a] - N.z[b]) ^ 2)
			if N.y[a] ~= N.y[b] then
				name, half = "spur", 9
			end
		elseif Island.inBox(x, z, 300) then
			name = "island"
		elseif Metro.inside(x, z) then
			local _, v = Metro.toCity(x, z)
			name, half = if v < Metro.V0 then "highway" else "velora", if v < Metro.V0 then 18 else 7
		elseif m > Land.REACH then
			name = "beyond"
		elseif x < Land.CITY_HI and z < Land.CITY_HI and x > Land.CITY_LO then
			name, half = "highvale", 9
		end
		table.insert(segs, { N.x[a], N.y[a], N.z[a], N.x[b], N.y[b], N.z[b], half, name })
	end
	local OldRoad = S("OldRoad")
	local function onLand(list, step)
		local out = {}
		for k = 2, #list do
			local a, b = list[k - 1], list[k]
			local d = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
			local n = math.max(1, math.ceil(d / 10))
			for q = if k == 2 then 0 else 1, n do
				local x, z = a[1] + (b[1] - a[1]) * q / n, a[2] + (b[2] - a[2]) * q / n
				table.insert(out, { x, Route.ground(x, z), z })
			end
		end
		return out
	end
	for _, c in Land.CAMPS do
		if c.track then
			road("track " .. c.kind, 4, onLand({ { c.track[1], c.track[2] }, { c.track[3], c.track[4] } }))
		end
	end
	for _, f in Land.FARMS do
		local back = Land.YARD_GAP + Land.YARD_D / 2
		road("farm drive", 5, onLand({ { f.x - f.ox * back, f.z - f.oz * back }, { f.x - f.ox * Land.YARD_D / 2, f.z - f.oz * Land.YARD_D / 2 } }))
	end
	if type(Land.OLD_ROAD) == "table" then
		local pts = {}
		for _, p in Land.OLD_ROAD do
			table.insert(pts, { p[1], p[3], p[2] })
		end
		road("oldroad", 8, pts)
	end
	-- Velora's gate streets and the suburb ring.
	local B, ring = Edge.BOX, Edge.STREET
	local function city(list)
		local out = {}
		for _, p in list do
			local x, z = Metro.toWorld(p[1], p[2])
			table.insert(out, { x, z })
		end
		return onLand(out)
	end
	road("suburb ring", 9, city({ { -130, B.v0 - ring }, { B.u0 - ring + 60, B.v0 - ring } }))
	road("suburb ring", 9, city({ { 130, B.v0 - ring }, { B.u1 + ring - 60, B.v0 - ring } }))
	road("suburb ring", 9, city({ { B.u0 - ring, B.v0 - ring + 60 }, { B.u0 - ring, B.v1 + ring - 60 } }))
	road("suburb ring", 9, city({ { B.u1 + ring, B.v0 - ring + 60 }, { B.u1 + ring, B.v1 + ring - 60 } }))
	road("suburb ring", 9, city({ { B.u0 - ring + 60, B.v1 + ring }, { B.u1 + ring - 60, B.v1 + ring } }))
	for _, u in Metro.U_LINES do
		if u > B.u0 + 60 and u < B.u1 - 60 then
			road("gate street", 8, city({ { u, B.v1 - 40 }, { u, B.v1 + ring } }))
			if u ~= 0 then
				road("gate street", 8, city({ { u, B.v0 + 40 }, { u, B.v0 - ring } }))
			end
		end
	end
	for _, v in Metro.V_LINES do
		if v > B.v0 + 60 and v < B.v1 - 60 then
			road("gate street", 8, city({ { B.u0 + 40, v }, { B.u0 - ring, v } }))
			road("gate street", 8, city({ { B.u1 - 40, v }, { B.u1 + ring, v } }))
		end
	end
	for _, u in { -Edge.FRONTAGE, Edge.FRONTAGE } do
		road("frontage", 8, city({ { u, Edge.SHOPS_FROM }, { u, B.v0 - ring } }))
	end
	-- The ways into the secret places: the manor's drive, the theme park's and the lab's old tracks,
	-- Blackgull's road and the Lost Valley's tracks.
	road("shack track", 4, onLand(Land.SHACK_TRACK))
	road("manor drive", 6, onLand(Land.MANOR.drive))
	local PT = Land.PARK.track
	road("park track", 4, onLand({ { PT[1], PT[2] }, { PT[3], PT[4] } }))
	do
		local list = {}
		for z = Land.LAB.z0, Land.LAB.face - 24, 20 do
			table.insert(list, { Land.labTrackX(z), z })
		end
		road("lab track", 4, onLand(list))
	end
	local Valley, Gull = S("LostValley"), S("Blackgull")
	for name, line in { ["valley track"] = Valley.TRACK, ["glade track"] = Valley.GLADE_TRACK } do
		local list = {}
		for k in line.x do
			table.insert(list, { line.x[k], line.z[k] })
		end
		road(name, 5, onLand(list))
	end
	do
		local list = {}
		for q = 0, Gull.ROAD.len, 10 do
			local x, z = Gull.at(Gull.ROAD, q)
			table.insert(list, { x, Gull.roadY(q), z })
		end
		road("blackgull road", 9, list)
	end
	local pts = {}
	for _, p in Island.EMBER_ROAD do
		table.insert(pts, { p.x, p.y, p.z })
	end
	road("ember", 9, pts)
	-- The Breakaway's ways where they leave the roads (shared/Breakaway): through the corn, over the ice
	-- and round the Badlands. (Not what it leaps: the ditches and the gorge under the broken bridge.)
	local Away = S("Breakaway")
	local function wild(k, from, to)
		local w, list = Away.way(k), {}
		for s = from, to, 8 do
			local over = false
			for _, m in w.marks do
				local d = math.abs((s - m.s + w.len / 2) % w.len - w.len / 2)
				over = over or (m.what == "leap" and d < 32) or (m.what == "jump" and d < 66)
			end
			if over then
				if #list > 1 then
					road("breakaway", 6, list)
				end
				list = {}
			else
				local x, y, z = Away.at(w, s)
				table.insert(list, { x, y, z })
			end
		end
		if #list > 1 then
			road("breakaway", 6, list)
		end
	end
	for _, m in Away.way(2).marks do
		if m.what == "corn" then
			wild(2, m.s, m.s + m.len)
		end
	end
	wild(4, 0, Away.way(4).len)
	wild(5, 0, Away.way(5).len)
	-- The Coast to Coast's pit stops: their concrete, and the ground a car turns in and out over.
	local C = S("CoastRace")
	for _, pit in C.PITS do
		local list = {}
		for d = -C.PAD.l / 2 - 2, C.PAD.l / 2 + 2, 8 do
			local x, y, z = C.at(pit.s + d, pit.side)
			table.insert(list, { x, y, z })
		end
		road("pit stop", 13, list)
	end
end
local CELL = 60
local grid = {}
local total = 0
for i, s in segs do
	total += math.sqrt((s[1] - s[4]) ^ 2 + (s[3] - s[6]) ^ 2)
	local r = s[7] + 2
	for cx = math.floor((math.min(s[1], s[4]) - r) / CELL), math.floor((math.max(s[1], s[4]) + r) / CELL) do
		for cz = math.floor((math.min(s[3], s[6]) - r) / CELL), math.floor((math.max(s[3], s[6]) + r) / CELL) do
			-- (A long piece's far corners: only cells it comes near.)
			local mx, mz = (cx + 0.5) * CELL, (cz + 0.5) * CELL
			local dx, dz = s[4] - s[1], s[6] - s[3]
			local t = math.clamp(((mx - s[1]) * dx + (mz - s[3]) * dz) / math.max(1e-6, dx * dx + dz * dz), 0, 1)
			if math.sqrt((s[1] + dx * t - mx) ^ 2 + (s[3] + dz * t - mz) ^ 2) < CELL * 0.71 + r then
				local key = cx * 100000 + cz
				grid[key] = grid[key] or {}
				table.insert(grid[key], i)
			end
		end
	end
end
print(`{#segs} pieces of road, {math.floor(total)} studs`)

-- ---- What stands in the world -------------------------------------------------------------------
local LOW, HIGH = 1.3, 8 -- a car's body over the road: lower is a kerb or paint, higher it drives under
local hits = {}
local floors = {} -- solid tops at the road's level, by cell (bridges, decks)
local count = 0
-- One box: centre cf, size, solid.
local function box(src, name, cf, w, h, d, solid, seen)
	count += 1
	local p = cf.Position
	local R, U, L = cf.RightVector, cf.UpVector, cf.LookVector
	local rx = (math.abs(R.X) * w + math.abs(U.X) * h + math.abs(L.X) * d) / 2
	local rz = (math.abs(R.Z) * w + math.abs(U.Z) * h + math.abs(L.Z) * d) / 2
	local ry = (math.abs(R.Y) * w + math.abs(U.Y) * h + math.abs(L.Y) * d) / 2
	if rx > 4000 then
		return
	end
	local best = nil
	local floored = false
	for cx = math.floor((p.X - rx) / CELL), math.floor((p.X + rx) / CELL) do
		for cz = math.floor((p.Z - rz) / CELL), math.floor((p.Z + rz) / CELL) do
			local list = grid[cx * 100000 + cz]
			if not list then
				continue
			end
			for _, i in list do
				local s = segs[i]
				local lo, hi = math.min(s[2], s[5]) + LOW, math.max(s[2], s[5]) + HIGH
				if solid and not floored and p.Y + ry > lo - LOW - 4 and p.Y - ry < lo and math.min(rx, rz) > 0.4 then
					floored = true
					table.insert(floors, { p.X, p.Y, p.Z, R.X, R.Y, R.Z, U.X, U.Y, U.Z, L.X, L.Y, L.Z, w, h, d })
				end
				if p.Y + ry < lo or p.Y - ry > hi then
					continue
				end
				-- Along the road's piece (inside this cell), across it, and up: is that point in the box?
				local dx, dy, dz = s[4] - s[1], s[5] - s[2], s[6] - s[3]
				local len = math.sqrt(dx * dx + dz * dz)
				if len < 0.01 then
					continue
				end
				dx, dy, dz = dx / len, dy / len, dz / len
				local mid = (p.X - s[1]) * dx + (p.Z - s[3]) * dz
				local reach = math.abs(dx) * rx + math.abs(dz) * rz
				local off = (p.X - s[1]) * -dz + (p.Z - s[3]) * dx
				local wide = math.abs(dz) * rx + math.abs(dx) * rz
				if off - wide > s[7] or off + wide < -s[7] or mid + reach < 0 or mid - reach > len then
					continue
				end
				local a0, a1 = math.max(0, mid - reach), math.min(len, mid + reach)
				local o0, o1 = math.max(-s[7], off - wide), math.min(s[7], off + wide)
				local na, no = math.clamp(math.ceil((a1 - a0) / 1), 1, 60), math.clamp(math.ceil((o1 - o0) / 0.5), 1, 60)
				local hit = nil
				for ia = 0, na do
					local a = a0 + (a1 - a0) * ia / na
					for io = 0, no do
						local o = o0 + (o1 - o0) * io / no
						local x, z = s[1] + dx * a - dz * o, s[3] + dz * a + dx * o
						for _, up in { LOW, 2.5, 4, 6, HIGH } do
							local y = s[2] + dy * a + up
							local qx, qy, qz = x - p.X, y - p.Y, z - p.Z
							if math.abs(qx * R.X + qy * R.Y + qz * R.Z) <= w / 2 + 0.05 and math.abs(qx * U.X + qy * U.Y + qz * U.Z) <= h / 2 + 0.05 and math.abs(qx * L.X + qy * L.Y + qz * L.Z) <= d / 2 + 0.05 then
								if not hit or math.abs(o) < math.abs(hit.off) then
									hit = { src = src, name = name, road = s[8], solid = solid, off = o, half = s[7], up = up, x = x, y = y - up, z = z, w = w, h = h, d = d, px = p.X, py = p.Y, pz = p.Z }
								end
							end
						end
					end
				end
				if hit and (not best or math.abs(hit.off) - hit.half < math.abs(best.off) - best.half) then
					best = hit
				end
			end
		end
	end
	if best then
		table.insert(hits, best)
	end
end

local function near(x, z, r)
	for cx = math.floor((x - r) / CELL), math.floor((x + r) / CELL) do
		for cz = math.floor((z - r) / CELL), math.floor((z + r) / CELL) do
			if grid[cx * 100000 + cz] then
				return true
			end
		end
	end
	return false
end

-- Pieces { u, v, y, w, h, d, ry, rx, rz } in a frame, as client/Farmland puts them down.
local function pieces(src, list, frame)
	for _, p in list do
		if p.s == "Model" or p.tree then
			if p.tree then
				-- (A tree: its trunk.)
				local at = frame * Vector3.new(p.u, p.y, p.v)
				local sc = p.sc or 1
				box(src, "tree " .. p.tree, CFrame.new(at) * CFrame.new(0, 5, 0), 1.6 * sc, 12, 1.6 * sc, p.solid == true)
				box(src, "crown " .. p.tree, CFrame.new(at) * CFrame.new(0, 9 * sc, 0), 9 * sc, 8 * sc, 9 * sc, false)
			end
			continue
		end
		if p.lod == "mid" or p.tier == "faronly" or p.t == 1 and not p.solid or not p.w then
			continue
		end
		local cf = frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0) * CFrame.Angles(p.rx or 0, 0, 0)
		box(src, p.n or "?", cf, p.w, p.h, p.d, p.solid == true)
	end
end
local function spot(src, s, reach)
	if near(s.x, s.z, reach or 260) then
		local list = if s.make then s.make() else s.pieces
		pieces(src .. (if s.kind then ":" .. tostring(s.kind) else "") .. (if s.tag then ":" .. tostring(s.tag) else ""), list or {}, CFrame.new(s.x, s.y - SINK, s.z) * CFrame.Angles(0, s.yaw or 0, 0))
	end
end
local t0 = os.clock()
local only = process.env.ONLY -- (a Lua pattern: just those sources, so runs can go side by side)
local function part(name, fn)
	if only and not string.match(only, "%f[%w]" .. string.gsub(name, "%s", "") .. "%f[%W]") then
		return
	end
	local n, h = count, #hits
	local ok, err = pcall(fn)
	print(string.format("%-14s %7d pieces %5d hits %5.1fs%s", name, count - n, #hits - h, os.clock() - t0, if ok then "" else "  FAILED " .. tostring(err)))
	t0 = os.clock()
end
local function folder(src, inst)
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") and (d.CanCollide or d.Transparency < 1) then
			local z, cf = d.Size, d.CFrame
			if cf.Position.Magnitude < 0.01 then
				-- (Put down by its Position alone, which Lune keeps apart from its CFrame.)
				local ok, at = pcall(function()
					return d.Position
				end)
				cf = if ok then CFrame.new(at) * cf.Rotation else cf
			end
			box(src, d.Parent.Name .. "." .. d.Name, cf, z.X, z.Y, z.Z, d.CanCollide)
		end
	end
end

local FarmProps = S("FarmProps")
local function framed(c)
	return CFrame.fromMatrix(Vector3.new(c.x, c.y - SINK, c.z), Vector3.new(c.ax, 0, c.az), Vector3.yAxis)
end
part("farms", function()
	for _, f in Land.FARMS do
		pieces("farm " .. f.seed, FarmProps.pieces(f.kind, f.seed, SEASON), framed(f))
	end
	for _, c in Land.CAMPS do
		pieces("camp " .. c.kind, FarmProps.camp(c.kind, c.name, c.seed, SEASON), framed(c))
		if c.post then
			local q = c.post
			pieces("camppost " .. c.kind, FarmProps.campPost(c.name, SEASON), CFrame.fromMatrix(Vector3.new(q.x, q.y - SINK, q.z), Vector3.new(q.dz, 0, -q.dx), Vector3.yAxis))
		end
	end
	local C = S("Storms").CENTER
	local frame = CFrame.fromMatrix(Vector3.new(C.x, C.y, C.z), Vector3.new(C.ax, 0, C.az), Vector3.yAxis)
	pieces("stormcenter", S("StormCenter").pieces(SEASON, function(u, v)
		local p = frame * Vector3.new(u, 0, v)
		return Land.sample(p.X, p.Z).h - C.y
	end), frame)
	local sb = S("SignalBox").site()
	frame = CFrame.new(sb.x, sb.y, sb.z) * CFrame.Angles(0, sb.yaw, 0)
	pieces("signalbox", S("SignalBox").pieces(SEASON, function(u, v)
		local p = frame * Vector3.new(u, 0, v)
		return Edge.sample(p.X, p.Z).h - sb.y
	end), frame)
end)
part("cells", function()
	local C = FarmProps.CELL
	local seen = {}
	for key in grid do
		local cx = math.floor(key / 100000 + 0.5)
		local cz = key - cx * 100000
		local ix, iz = math.floor((cx + 0.5) * CELL / C), math.floor((cz + 0.5) * CELL / C)
		local m = math.max(math.abs(ix * C), math.abs(iz * C))
		if not seen[`{ix},{iz}`] and m > Land.INNER - C and m < Land.REACH + C then
			seen[`{ix},{iz}`] = true
			pieces("cell", (FarmProps.cell(Land, ix, iz, SEASON)), CFrame.identity)
		end
	end
end)
part("highvale", function()
	for _, s in S("Downtown").spots(Land, SEASON) do
		spot("highvale", s)
	end
end)
part("velora", function()
	for _, s in Metro.spots(SEASON, true) do
		spot("velora", s)
	end
end)
part("fixed", function()
	for _, p in Edge.all(SEASON, "#ffffff", function() end) do
		box("metro fixed", p.n, CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(p.rx or 0, 0, 0) * CFrame.Angles(0, 0, p.rz or 0), p.w, p.h, p.d, p.solid == true)
	end
end)
-- Every shared module with spots(): what client/Farmland draws, and whatever's added to it.
for _, name in { "IslandTown", "IslandCoast", "IslandSpots", "IslandEmber", "EruptionKit", "IslandJungle", "IslandCover", "IslandSites", "IslandRaces", "IslandRentals", "IslandTemple", "DesertTown", "DesertSites", "DesertPlaces", "DesertRally", "DesertSpeed", "DesertHQ", "DesertQuests", "DesertCover", "SnowTown", "SnowPlaces", "SnowLifts", "SnowSlopes", "IceRaces", "SnowLake", "SnowLeapSite", "ValePlaces", "SnowWoods", "ValleyPlaces", "PrisonPlaces", "Route55", "OldTown", "FathomGate", "FathomExit" } do
	part(name, function()
		for _, s in S(name).spots(SEASON) do
			spot(name, s, 700)
		end
	end)
end
part("islandroad", function()
	for _, q in Island.roadSpots() do
		spot("IslandRoad", q)
	end
end)
part("cityprops", function()
	local Hits = S("PropHits")
	local all = Metro.props()
	for _, l in { S("Downtown").props(Land), Edge.props() } do
		for _, q in l do
			table.insert(all, q)
		end
	end
	for _, p in all do
		if not near(p.x, p.z, 40) then
			continue
		end
		local at = CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.yaw or 0, 0)
		if p.box then
			local b = p.box
			box("cityprops", "box " .. p.name, at * CFrame.new(b[1], b[5] / 2, b[2]), b[3], b[5], b[4], true)
		elseif p.name == "car" then
			box("cityprops", "parked car", at * CFrame.new(0, 2.5, 0), 6.4, 5, 15, true)
		else
			for _, h in Hits.shapes(p.name, p.scale) or {} do
				box("cityprops", p.name, at * CFrame.new(h.at[1], h.at[2], h.at[3]), h.size[1], h.size[2], h.size[3], true)
			end
		end
	end
end)
part("trees", function()
	for k, list in { land = Land.trees(SEASON), edge = Edge.trees(SEASON) } do
		for _, t in list do
			-- { x, z, y, kind, yaw, scale }
			local sc = t[6] or 1
			box("trees " .. k, "trunk " .. tostring(t[4]), CFrame.new(t[1], t[3] + 5, t[2]), 2 * sc, 14, 2 * sc, true)
			box("trees " .. k, "crown " .. tostring(t[4]), CFrame.new(t[1], t[3] + 10 * sc, t[2]), 9 * sc, 11 * sc, 9 * sc, false)
		end
	end
end)
part("oldroad", function()
	for _, p in S("OldRoad").pieces(SEASON) do
		-- (Its pieces are in the world's frame, each with its own turn.)
		box("oldroad", p.n, CFrame.new(p.x, p.y, p.z, unpack(p.r)), p.w, p.h, p.d, p.solid == true)
	end
end)
part("signposts", function()
	local f = Instance.new("Folder")
	f.Parent = game.Workspace
	folder("signposts", emu.require(SSS.Server.Signposts).start(f) or f)
end)
part("world", function()
	local TownView = emu.require(SSS.Server.TownView)
	TownView.sharedGround = true
	local world = emu.require(SSS.Server.World).build(game.Workspace, TownView.MEADOW, function() end, TownView.GRASS)
	_G.world = world
	folder("world", world)
end)
part("scatter", function()
	-- What the clients plant and stand along the roads as the camera goes by (as treeroads).
	local Builder = emu.require(RS.Shared.Models.Builder)
	Emu.fakeMeshPacks(emu)
	Builder.loadMeshes(1)
	Builder.previewMeshes = true
	local cam = Instance.new("Camera")
	cam.FieldOfView = 70
	cam.ViewportSize = roblox.Vector2.new(1280, 800)
	game.Workspace.CurrentCamera = cam
	local TownView = emu.require(SSS.Server.TownView)
	TownView.sharedGround = true
	local world = emu.require(SSS.Server.World).build(game.Workspace, TownView.MEADOW, function() end, TownView.GRASS)
	world.Name = "World"
	local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local life, trial = emu.require(Client.WorldLife).attach(world), emu.require(Client.TrialScenery).attach(world)
	local seen = {}
	local names = {}
	for _, l in { -3500, -2100, -700, 0, 700, 2100, 3500 } do
		for s = -3600, 3600, 300 do
			for _, eye in { Vector3.new(s, 40, l), Vector3.new(l, 40, s) } do
				cam.CFrame = CFrame.new(eye)
				life(1, eye, nil, false)
				trial(eye)
				for _, c in game.Workspace:GetChildren() do
					if c ~= world and c:IsA("Folder") and not string.match(c.Name, "[Cc]ar") and c.Name ~= "RoadTraffic" and c.Name ~= "Riders" then
						for _, d in c:GetDescendants() do
							if d:IsA("BasePart") and (d.CanCollide or d.Transparency < 1) and d.CFrame.Position.Y > -50 then
								local p, z = d.CFrame.Position, d.Size
								local key = string.format("%.1f,%.1f,%.1f,%s", p.X, p.Y, p.Z, d.Name)
								if not seen[key] then
									seen[key] = true
									names[c.Name] = (names[c.Name] or 0) + 1
									box("scatter " .. c.Name, d.Parent.Name .. "." .. d.Name, d.CFrame, z.X, z.Y, z.Z, d.CanCollide)
								end
							end
						end
					end
				end
			end
		end
	end
	print(serde.encode("json", names))
end)
part("trialgates", function()
	local Routes = S("TrialRoutes")
	local Gates = emu.require(SSS.Server.TrialGates)
	local t = emu.require(SSS.Server.Trials).new({ pay = function() end })
	local w = Instance.new("Folder")
	w.Parent = game.Workspace
	for _, r in Routes.LIST do
		Gates.build(w, r, t.gates[r.id], 1400)
	end
	folder("trialgates", w)
end)
part("coastsites", function()
	local w = Instance.new("Folder")
	w.Parent = game.Workspace
	emu.require(SSS.Server.CoastSites).build(w)
	folder("coastsites", w)
end)
for _, m in { "Landscape", "FunSpots" } do
	part("server " .. m, function()
		local w = Instance.new("Folder")
		w.Name = "W" .. m
		w.Parent = game.Workspace
		local M = emu.require(SSS.Server[m])
		if m == "Landscape" then
			-- (The Old Road's telephone wires read Position, which the emulator lacks.)
			local Old = S("OldRoad")
			local all = Old.pieces
			Old.pieces = function(season)
				local out = {}
				for _, p in all(season) do
					if not p.wire then
						table.insert(out, p)
					end
				end
				return out
			end
		end
		local ok, err
		if m == "Landscape" then
			ok, err = pcall(M.build, w, roblox.Color3.fromHex("#ffffff"), SEASON)
		else
			ok, err = pcall(M.start, w, SEASON)
			-- (Everything's built by the time it listens for prompts, which the emulator can't do.)
			ok = ok or string.find(tostring(err), "PromptTriggered", 1, true) ~= nil
		end
		for _, c in game.Workspace:GetChildren() do
			if c ~= _G.world and not c:GetAttribute("Counted") and c.Name ~= "Camera" then
				c:SetAttribute("Counted", true)
				folder(m, c)
			end
		end
		if not ok then
			error(err)
		end
	end)
end
fs.writeFile(process.env.JSON or "build/roadblocks.json", serde.encode("json", hits))
fs.writeFile((process.env.JSON or "build/roadblocks.json") .. ".floors", serde.encode("json", floors))
if process.env.SEGS and process.env.SEGS ~= "" then
	fs.writeFile(process.env.SEGS, serde.encode("json", segs))
end
print(#hits, "hits", #floors, "floors")
