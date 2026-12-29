--!nocheck
-- Velora's suburbs as a player sees them, for a look: the streets (shared/SuburbStreets), homes and
-- their yards (shared/SuburbYards), shops, parks and street props (client/CityProps' models), on the
-- Terrain's voxels as server/Landscape writes them, with the city's towers as boxes behind.
--
--   rojo build -o build/place.rbxl
--   lune run tools/emulate/suburbs.luau build/place.rbxl <eye u,v,h> <look u,v,h> [out.json]
--   node tools/emulate/render.mjs <web repo> build/suburbs.json build/suburbs.png - '<camera json printed>'
--
-- u/v are in the city's frame (shared/Metro), h over the suburbs' level. SEASON=summer for another
-- season's yards and streets (the models keep the Catalog's). SHEET=1: every home design on its own
-- plot instead, in rows, fronts to the camera. THINGS=1 (or another seed): what stands in the yards.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Vector3, CFrame, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3

local function triple(s, def)
	local t = {}
	for n in string.gmatch(s or def, "[^,]+") do
		table.insert(t, tonumber(n))
	end
	return t
end
local E = triple(process.args[2], "600,9190,30")
local L = triple(process.args[3], "760,9220,0")
local out = process.args[4] or "build/suburbs.json"
local REACH = tonumber(process.env.REACH or "420")

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local RS = emu.game:GetService("ReplicatedStorage")
local Shared = RS.Shared
local Metro = emu.require(Shared.Metro)
local Edge = emu.require(Shared.MetroEdge)
local Streets = emu.require(Shared.SuburbStreets)
local Yards = Shared:FindFirstChild("SuburbYards") and emu.require(Shared.SuburbYards)
local Catalog = emu.require(Shared.Models.Catalog)
local Builder = emu.require(Shared.Models.Builder)
local Grand = emu.require(Shared.Models.Grand)
local PropHits = emu.require(Shared.PropHits)
local data = emu.require(Shared.Game.data)
local Paint = emu.require(Shared.Models.Paint)
local Gui = require("./gui")
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
local levels = emu.game:GetService("ServerScriptService").Server.Levels
for kind in Edge.DESIGNS do
	Builder.addModels(emu.require(levels[kind]))
end
local season = process.env.SEASON or Catalog.SEASON

local parts = {}
local function add(p, frame, n)
	if p.hidden or p.who or (p.t or 0) >= 1 then
		return
	end
	local cf = frame * CFrame.new(p.u or 0, p.y, p.v or 0) * CFrame.Angles(0, p.ry or 0, 0)
	if p.u then
		cf = cf * CFrame.Angles(0, 0, p.rz or 0) * CFrame.Angles(p.rx or 0, 0, 0)
	else
		cf = cf * CFrame.Angles(p.rx or 0, 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
	end
	local x, y, z, a, b, c, d, e, f, g, h, i = cf:GetComponents()
	table.insert(parts, {
		shape = if p.s == "Egg" then "ellipsoid" else p.s or "Block",
		cf = { x, y, z, a, b, c, d, e, f, g, h, i },
		size = { p.w, p.h, p.d },
		color = string.gsub(p.c, "#", ""),
		material = p.m or "SmoothPlastic",
		transparency = p.t or 0,
		name = p.n or n,
		text = if p.text then { text = p.text, color = "ffffff", font = "LuckiestGuy" } else nil,
	})
end
local function model(m)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local q = Gui.partOf(d)
			q.name = m.Name
			table.insert(parts, q)
		end
	end
end
local pool = {}
for _, c in data.CARS do
	if not c.bucks and (c.price or 0) > 0 and c.price <= 22000 and c.colors and #c.colors > 0 then
		table.insert(pool, c)
	end
end
table.sort(pool, function(a, b)
	return a.price < b.price
end)
-- A prop as client/CityProps builds it.
local function prop(p, at)
	local m
	if p.name == "car" then
		local def = pool[p.seed % #pool + 1]
		m = Builder.build(def.id)
		if m then
			Paint.apply(m, Paint.jobOf({ color = def.colors[(p.seed // 7) % #def.colors + 1] }))
			m:ScaleTo(0.8)
		end
	else
		m = Builder.build(p.name)
		if m then
			if season then
				for _, d in m:GetDescendants() do
					local hide = d:GetAttribute("Hide")
					if type(hide) == "string" and string.find(hide, season, 1, true) then
						d:Destroy()
					end
				end
				local extra = Builder.build(`season:{p.name}:{season}`)
				if extra then
					for _, d in extra:GetChildren() do
						d.Parent = m
					end
				end
			end
			if p.name == "tree@1" or p.name == "pine@1" then
				local foot = m:GetPivot()
				for _, d in m:GetDescendants() do
					if d:IsA("Part") and d.Shape.Name == "Cylinder" and d.Size.X < 0.3 and math.abs(foot:PointToObjectSpace(d.CFrame.Position).Y) < 1 then
						d:Destroy()
					end
				end
			end
			if p.scale ~= 1 then
				m:ScaleTo(m:GetScale() * p.scale)
			end
		end
	end
	if not m then
		print("no model", p.name)
		return
	end
	if p.paint then
		for _, d in m:GetDescendants() do
			local to = d:IsA("BasePart") and p.paint["#" .. string.lower(d.Color:ToHex())]
			if to then
				d.Color = Color3.fromHex(to)
			end
		end
	end
	m:PivotTo((at or CFrame.new(p.x, p.y - (PropHits.FOOT[p.name] or 0) * p.scale, p.z)) * CFrame.Angles(0, if at then 0 else p.yaw, 0))
	if p.box then
		Grand.glazeModel(m)
	end
	m.Name = p.name
	model(m)
end

local eye, look
if process.env.THINGS then
	local k = Yards.lookOf(season)
	for i, name in Yards.PICK do
		local col, row = (i - 1) % 5, (i - 1) // 5
		Yards.THINGS[name].draw(function(p, a, b)
			p.u, p.v = a, b
			add(p, CFrame.new((col - 2) * 16, 0, row * 17))
		end, k, tonumber(process.env.THINGS) + i)
	end
	add({ n = "Floor", y = -0.5, w = 200, h = 1, d = 200, c = if k.winter then "#dfe5ea" else "#7fae5a", m = "Grass" }, CFrame.new(0, 0, 0))
	eye, look = Vector3.new(0, 26, 52), Vector3.new(0, 0, 8)
elseif process.env.SHEET then
	local names = {}
	for _, list in Edge.DESIGNS do
		for _, d in list do
			table.insert(names, d[1])
		end
	end
	table.sort(names)
	for i, name in names do
		local col, row = (i - 1) % 8, (i - 1) // 8
		prop({ name = name, scale = 1, seed = 1, box = { 0, 0, 1, 1, 1 } }, CFrame.new((col - 3.5) * 66, 0, -row * 80))
		print(i, name)
	end
	add({ n = "Floor", y = -0.5, w = 700, h = 1, d = 500, c = "#7fae5a", m = "Grass" }, CFrame.new(0, 0, -120))
	eye = Vector3.new(0, 420, 150)
	look = Vector3.new(0, 0, -110)
else
	local function world(t)
		local x, z = Metro.toWorld(t[1], t[2])
		return Vector3.new(x, Edge.Y + t[3], z)
	end
	eye, look = world(E), world(L)
	-- (What's near is measured from between the eye and what it looks at.)
	local mid = eye:Lerp(look, 0.5)
	local function near(x, z, r)
		return Vector3.new(x - mid.X, 0, z - mid.Z).Magnitude < (r or REACH)
	end
	for _, list in { Metro.fixed(season), Edge.fixed(season), Edge.ground(season, Catalog.MEADOW), if process.env.OLD then {} else Streets.fixed(Edge, season, Catalog.MEADOW) } do
		for _, p in list do
			if near(p.x, p.z, REACH + math.max(p.w, p.d) / 2) then
				add(p, CFrame.new(p.x, 0, p.z))
			end
		end
	end
	-- The Terrain, a voxel's column at a time, like ones along z joined.
	local COLOURS = { Snow = "#f4f7fa", Grass = Catalog.MEADOW or "#7fae5a", Asphalt = "#9ba1a8", Pavement = "#d6d2c8", Rock = "#8f8a84", Slate = "#6e6b68", Ground = "#8a7257" }
	local V = 4
	for ix = math.floor((mid.X - REACH) / V), math.ceil((mid.X + REACH) / V) do
		local run
		local function flush()
			if run then
				add({ n = "Terrain", w = V, h = 40, d = (run.z1 - run.z0) * V, y = run.h - 20, c = COLOURS[run.m] or "#ff00ff", m = run.m }, CFrame.new((ix + 0.5) * V, 0, (run.z0 + run.z1) / 2 * V))
			end
			run = nil
		end
		for iz = math.floor((mid.Z - REACH) / V), math.ceil((mid.Z + REACH) / V) do
			local x, z = (ix + 0.5) * V, (iz + 0.5) * V
			local h, m
			if near(x, z) and Edge.inside(x, z) and not Edge.solid(x, z, 3) then
				local s = Edge.sample(x, z)
				local dx = Edge.sample(x + 4, z).h - Edge.sample(x - 4, z).h
				local dz = Edge.sample(x, z + 4).h - Edge.sample(x, z - 4).h
				m = Edge.material(x, z, s, math.sqrt(dx * dx + dz * dz) / 8, season)
				h = math.round((s.h - Edge.bed(x, z, s.road)) * 20) / 20
			end
			if not run or run.h ~= h or run.m ~= m then
				flush()
				if h then
					run = { h = h, m = m, z0 = iz, z1 = iz + 1 }
				end
			else
				run.z1 = iz + 1
			end
		end
		flush()
	end
	for _, t in Metro.towers(true) do
		if near(t[1], t[3], 2400) then
			add({ n = "Tower", y = t[2], w = t[4], h = t[5], d = t[6], ry = t[7], c = t[8], m = "Concrete" }, CFrame.new(t[1], 0, t[3]))
		end
	end
	for _, q in Edge.props() do
		if near(q.x, q.z) then
			prop(q)
		end
	end
	local count = { near = 0, fine = 0, mid = 0, both = 0 }
	for _, list in if process.env.OLD then {} else { Streets.paint(Edge), if Yards then Yards.spots(Edge, season, Catalog.MEADOW) else {} } do
		for _, s in list do
			if near(s.x, s.z) then
				local frame = CFrame.new(s.x, s.y - 0.6, s.z) * CFrame.Angles(0, s.yaw, 0)
				for _, p in s.make() do
					count[p.lod] += 1
					if p.lod ~= "mid" then
						add(p, frame)
					end
				end
			end
		end
	end
	print("yard and paint pieces", count.near, count.fine, count.mid, count.both)
end
fs.writeFile(out, serde.encode("json", { parts = parts }))
print(#parts, "parts")
print(serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = tonumber(process.env.FOV or "60"), near = 1 }))
