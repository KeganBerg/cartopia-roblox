--!nocheck
-- Builds one of the game's places with the game's own client code, as a player walking through it
-- would see it, and writes every part it drew for tools/check/assetfit.mjs:
--
--   lune run tools/check/areadump.luau build/place.rbxl <area> build/areas/<area>.json
--
-- The player is stood at each of the area's walk points in turn (WALK below: the place's entrance
-- and the spots inside), the client's frame loops are stepped there, and whatever is in the
-- Workspace then is kept (a part built at several stops counts once). PHONE=1 builds what phones
-- and low graphics build.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("../emulate/roblox")
local roblox = require("@lune/roblox")
local Gui = require("../emulate/gui")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

-- (Lune has no BasePart.Position; the clients read the player's from their root part.)
pcall(roblox.implementProperty, "BasePart", "Position", function(self)
	return self.CFrame.Position
end, function(self, v)
	self.CFrame = self.CFrame.Rotation + v
end)

-- (The same run every time: the clients' random flickers, rats and jitters seeded alike.)
math.randomseed(1)
_G.serverTimeNow = function()
	return 1000
end

local area = process.args[2] or "icecave"
local out = process.args[3] or `build/areas/{area}.json`
_G.emuPartNames = true

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
pcall(function()
	emu.require(RS.Shared.Models.Builder).previewMeshes = true
end)
-- (Townspeople wear their meshes here as in the game, not the plain stand-ins they have until
-- those arrive.)
emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.AvatarMeshes).preview = true
local Places = emu.require(RS.Shared.Places)
local Landscape = emu.require(RS.Shared.Landscape)

local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Reach", 6300)
world.Parent = game.Workspace
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, name in { "IceCave", "ThemePark", "Cove", "Skyframe", "SkyRun", "Sewer", "Catacombs", "StarCircle", "SideQuests", "Act", "Town" } do
	local ev = Instance.new("RemoteEvent")
	ev.Name = name
	ev.Parent = remotes
end
remotes.Parent = RS

local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
local playerGui = Instance.new("PlayerGui")
playerGui.Parent = player
local character = Instance.new("Model")
character.Name = "Player1"
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Size = Vector3.new(2, 2, 1)
root.Anchored = true
root.Parent = character
local hum = Instance.new("Humanoid")
hum.Health = 100
hum.MaxHealth = 100
hum.WalkSpeed = 16
hum.Parent = character
pcall(roblox.implementMethod, "Humanoid", "GetState", function()
	return roblox.Enum.HumanoidStateType.Running
end)
pcall(roblox.implementMethod, "Humanoid", "ChangeState", function() end)
character.PrimaryPart = root
character.Parent = game.Workspace
player.Character = character
local cam = game.Workspace.CurrentCamera

-- ---- The places, and where to stand in each ----------------------------------------------------
-- Each: the client module that builds it, the player's attributes it reads (a puzzle part-way, so
-- every piece that a state shows is built at least once) and its walk: points { x, y, z } to stand.

local function spotWalk(id)
	local s = Places.secretSpot(id)
	assert(s, `no spot for {id}`)
	return { { s.x, s.y + 3, s.z, s.lx or s.x, s.lz or s.z } }
end

local AREAS = {}
AREAS.icecave = {
	client = "IceCave",
	attrs = { IceCave = "have=c,v;lit=c;open=0" },
	walk = function()
		local Cave = emu.require(RS.Shared.IceCave)
		local list = spotWalk("icecave")
		for _, k in { "CRYSTALS", "SOCKETS", "SPOTS" } do
			if type(Cave[k]) == "table" then
				for _, c in Cave[k] do
					if type(c) == "table" and c.x then
						table.insert(list, { c.x, (c.y or 0) + 3, c.z })
					end
				end
			end
		end
		return list
	end,
}
-- The ice cave's final chapter (Cave.chapter(): the keepsakes, the Deep Freeze), built from the
-- keepsakes step on: the quest there, the vault open.
AREAS.deepfreeze = {
	client = "IceCave",
	attrs = { IceCave = "have=c,v,p,g;lit=c,p,v,g;open=1", IceVault = true, SideQuests = "icecave=3", IceKeeps = "000000" },
	walk = function()
		local Cave = emu.require(RS.Shared.IceCave)
		local list = spotWalk("icecave")
		for _, k in Cave.KEEPS do
			table.insert(list, { k.x, k.y + 3, k.z })
		end
		for i, h in Cave.FREEZE_HOPS do
			if i % 4 == 1 or i == #Cave.FREEZE_HOPS then
				table.insert(list, { h.x, h.y + 3, h.z })
			end
		end
		return list
	end,
}
AREAS.funland = {
	client = "ThemePark",
	walk = function()
		local Park = emu.require(RS.Shared.ThemePark)
		local list = spotWalk("funland")
		if Park.CX and Park.CZ then
			table.insert(list, { Park.CX, (Park.Y or list[1][2]) + 3, Park.CZ })
		end
		return list
	end,
}
AREAS.cove = { client = "Cove", walk = function()
	return spotWalk("cove")
end }
AREAS.skyframe = { client = "Skyframe", walk = function()
	return spotWalk("skyframe")
end }
AREAS.rooftop = {
	client = "SkyRun",
	walk = function()
		local Sky = emu.require(RS.Shared.SkyRun)
		local list = spotWalk("rooftop")
		for _, c in Sky.checks() do
			table.insert(list, { c.x, c.y + 4, c.z })
		end
		return list
	end,
}
AREAS.sewer = {
	client = "Sewer",
	walk = function()
		local Sewer = emu.require(RS.Shared.Sewer)
		local list = spotWalk("sewer")
		local maze = Sewer.maze()
		local n = maze.n or maze.size or 8
		local m = maze.m or n
		for i = 0, n - 1 do
			for j = 0, m - 1 do
				local x, z = Sewer.cellWorld(i, j)
				table.insert(list, { x, Sewer.FLOOR + 3, z })
			end
		end
		return list
	end,
}
AREAS.catacombs = {
	client = "Catacombs",
	walk = function()
		local Cata = emu.require(RS.Shared.Catacombs)
		local s = Cata.SHACK
		local list = { { s.x, s.y + 3, s.z } }
		local O, step = Cata.ORIGIN, Cata.CHUNK
		for _, L in Cata.LEVELS do
			for lx = L.x0, L.x1, step do
				for lz = L.z0, L.z1, step do
					table.insert(list, { O.x + lx, L.y + 3, O.z + lz })
				end
			end
		end
		return list
	end,
}

-- The Skyframe is written straight from its pieces (the way tools/emulate/skyframe.luau draws it):
-- its client's build runs out of memory in Lune.
AREAS.skyframe = {
	pieces = function()
		local Sky = emu.require(RS.Shared.Skyframe)
		local list = {}
		for _, p in Sky.pieces() do
			table.insert(list, p)
		end
		for _, m in Sky.MOVERS do
			for _, p in Sky.moverPieces(m) do
				table.insert(list, p)
			end
		end
		return list
	end,
}

-- Pieces in a frame (x, y, z, turned yaw) into world pieces, turned as Farmland.make does.
local function framed(list, out, fx, fy, fz, yaw)
	local function mul(a, b)
		local o = {}
		for i = 0, 2 do
			for j = 0, 2 do
				o[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[j + 4] + a[i * 3 + 3] * b[j + 7]
			end
		end
		return o
	end
	local function rot(axis, t)
		local c, s = math.cos(t), math.sin(t)
		if axis == "y" then
			return { c, 0, s, 0, 1, 0, -s, 0, c }
		elseif axis == "z" then
			return { c, -s, 0, s, c, 0, 0, 0, 1 }
		end
		return { 1, 0, 0, 0, c, -s, 0, s, c }
	end
	local c, s = math.cos(yaw), math.sin(yaw)
	for _, p in list do
		-- (Trees are TownTrees models; "faronly" stand-ins are never drawn with the near pieces.)
		if p.s == "Model" or p.tier == "faronly" then
			continue
		end
		local q = table.clone(p)
		q.x = fx + p.u * c + p.v * s
		q.z = fz - p.u * s + p.v * c
		q.y = fy + p.y
		local r = mul(rot("y", yaw + (p.ry or 0)), rot("z", p.rz or 0))
		if p.rx then
			r = mul(r, rot("x", p.rx))
		end
		q.r = r
		table.insert(out, q)
	end
	return out
end

-- Bunker 9: Gull Island's boathouse, the three masts on their hills, the levels and the silo.
AREAS.bunker = {
	pieces = function()
		local Bk = emu.require(RS.Shared.Bunker)
		local out = {}
		framed(Bk.islandPieces(), out, Bk.ISLAND.x, 0, Bk.ISLAND.z, 0)
		framed(Bk.pieces(), out, Bk.ISLAND.x, 0, Bk.ISLAND.z, 0)
		for k, sp in Bk.mastSpots() do
			local c, sn = math.cos(sp.yaw), math.sin(sp.yaw)
			framed(Bk.mastPieces(k, function(u, v)
				return Landscape.sample(sp.x + u * c + v * sn, sp.z - u * sn + v * c).h - sp.y
			end), out, sp.x, sp.y, sp.z, sp.yaw)
		end
		return out
	end,
}

-- Gus's pipes behind the sewer maze's vent (shared/GusPipes: its pieces are already in the world).
AREAS.guspipes = {
	pieces = function()
		local G = emu.require(RS.Shared.GusPipes)
		local out = {}
		for _, seg in G.segments() do
			local list = {}
			for _, q in seg.pieces do
				local c = table.clone(q)
				c.u, c.v = q.x, q.z
				table.insert(list, c)
			end
			framed(list, out, 0, 0, 0, 0)
		end
		return out
	end,
}

-- The Midnight Museum on its Velora block (its street level is the city's, not the hills').
AREAS.museum = {
	pieces = function()
		local Mu = emu.require(RS.Shared.Museum)
		local out = {}
		local x0, z0 = Mu.toWorld(0, 0)
		framed(Mu.pieces(), out, x0, Mu.worldY(0), z0, Mu.YAW)
		return out
	end,
}

-- The Velora Motor Museum on the old town's front street (shared/MotorMuseum), a day's exhibits in it.
AREAS.motormuseum = {
	pieces = function()
		local Mo = emu.require(RS.Shared.MotorMuseum)
		local Halls = emu.require(RS.Shared.MotorHalls)
		local out = {}
		local x0, z0 = Mo.toWorld(0, 0)
		framed(Halls.building(), out, x0, Mo.worldY(0), z0, Mo.YAW)
		framed(Halls.exhibits(20815), out, x0, Mo.worldY(0), z0, Mo.YAW)
		return out
	end,
}

-- And after dark (shared/MotorNightKit): its shut doors, everyone's eyes, and what the halls get.
AREAS.motornight = {
	pieces = function()
		local Mo = emu.require(RS.Shared.MotorMuseum)
		local Halls = emu.require(RS.Shared.MotorHalls)
		local Kit = emu.require(RS.Shared.MotorNightKit)
		local Ring = emu.require(RS.Shared.MotorRing)
		local out = {}
		local x0, z0 = Mo.toWorld(0, 0)
		local y0 = Mo.worldY(0)
		-- (Big Six's own shut top and Pip's stand are put away at night: client/MotorNight.)
		local day = {}
		for _, p in Halls.building() do
			if p.tag ~= "bigsix:shut" and p.tag ~= "pipstand" then
				table.insert(day, p)
			end
		end
		framed(day, out, x0, y0, z0, Mo.YAW)
		framed(Halls.exhibits(20815), out, x0, y0, z0, Mo.YAW)
		for _, list in { Kit.doors(), Kit.eyes(20815), Kit.lights(), Kit.engine(), Kit.crash() } do
			framed(list, out, x0, y0, z0, Mo.YAW)
		end
		-- (The shutters' boxes and their plates, drawn as if at the origin, round the drive.)
		local function round(list, s, off, turn)
			local a, l, da, dl = Ring.at(s, off)
			local x, z = Mo.toWorld(a, l)
			framed(list, out, x, Mo.worldY(Mo.P), z, Mo.YAW + turn(da, dl))
		end
		for _, s in Ring.SHUTTERS do
			round(Kit.housing(), s, 0, Halls.facing)
		end
		for n, q in Ring.PLATES do
			round(Kit.plate(n), q.s, q.off, Halls.heading)
		end
		return out
	end,
}

-- The Velora Reserve bank and The Hideout garage behind it (shared/Reserve: heists).
AREAS.reserve = {
	pieces = function()
		local Re = emu.require(RS.Shared.Reserve)
		local out = {}
		local x0, z0 = Re.toWorld(0, 0)
		framed(Re.pieces(), out, x0, Re.worldY(0), z0, Re.YAW)
		return out
	end,
}

-- Crew Row (shared/CrewRow): the six warehouses, one at each level, one empty.
AREAS.crewrow = {
	pieces = function()
		local Row = emu.require(RS.Shared.CrewRow)
		local out = {}
		local x0, z0 = Row.toWorld(0, 0)
		local y0 = Row.STREET_Y
		framed(Row.pieces(), out, x0, y0, z0, Row.YAW)
		local names = { "JETT", "MILO", "ASH", "RIO", "NOVA", "KIT", "DOT", "BO", "ZEE", "TANK", "MEI", "ACE", "PIP", "RED", "LOU", "SOL", "UMA", "HANK", "GOLD", "JOY" }
		local function look(name, emblem, color, level, n)
			local drivers, cars = {}, {}
			for i = 1, n do
				drivers[i] = { id = i, name = names[i], role = if i == 1 then "leader" elseif i < 4 then "co_leader" else "member" }
				cars[i] = names[i]
			end
			return { name = name, tag = "TEST", emblem = emblem, color = color, level = level, drivers = drivers, cars = cars, war = if level > 1 then { us = 151, them = 98, emblem = "👑", color = "#ffb300" } else nil, trophies = if level > 2 then { wins = 25, league = "Diamond", goals = 40, heists = 100 } else nil }
		end
		local looks = { look("Neon Six", "🐉", "#00897b", 1, 5), look("Night Riders", "🐺", "#8e24aa", 4, 20), look("Flame Club", "🔥", "#ff7043", 2, 9), look("Bolt Brigade", "⚡", "#1e88e5", 3, 14), look("Crown Kings of the Road", "👑", "#fdd835", 3, 12) }
		for i, u in Row.UNITS do
			local l = looks[i]
			if l then
				framed(Row.front(u, l), out, x0, y0, z0, Row.YAW)
				framed(Row.inside(u, l), out, x0, y0, z0, Row.YAW)
			else
				framed(Row.empty(u), out, x0, y0, z0, Row.YAW)
			end
		end
		return out
	end,
}

-- The Diamond Exchange across Park Street from it (shared/Exchange: the third heist).
AREAS.exchange = {
	pieces = function()
		local Ex = emu.require(RS.Shared.Exchange)
		local out = {}
		local x0, z0 = Ex.toWorld(0, 0)
		framed(Ex.pieces(), out, x0, Ex.worldY(0), z0, Ex.YAW)
		return out
	end,
}

-- The Phantom of the Highway's memorials (QuestProps' groups for the quest).
AREAS.phantom = {
	pieces = function()
		local QuestProps = emu.require(RS.Shared.QuestProps)
		local out = {}
		for _, g in QuestProps.build("summer") do
			if g.quest == "phantom" then
				local n = #out
				framed(g.pieces, out, g.x, g.y, g.z, g.yaw)
				-- (Danny's stands on the highway's deck, over the valley: its floor is the deck.)
				if g.y - Landscape.sample(g.x, g.z).h > 4 then
					for i = n + 1, #out do
						out[i].floorAt = g.y
					end
				end
			end
		end
		return out
	end,
}

-- The Breakaway's ditches, broken bridge and posters (shared/BreakawayProps), on the ground they stand on.
AREAS.breakaway = {
	pieces = function()
		local QuestProps = emu.require(RS.Shared.QuestProps)
		local out = {}
		for _, g in QuestProps.build("summer") do
			if g.quest == "breakaway" then
				local n = #out
				framed(g.pieces, out, g.x, g.y, g.z, g.yaw)
				-- (Velora's poster stands on its pavement, over the valley.)
				if g.y - Landscape.sample(g.x, g.z).h > 4 then
					for i = n + 1, #out do
						out[i].floorAt = g.y
					end
				end
			end
		end
		return out
	end,
}

-- The countryside past the ring road, in winter (the season it's in most of the time players see
-- it now): the Old Velora Road's poles, barricades and tunnel (shared/OldRoad, world pieces),
-- and round a spot on each side of the band (the old road's start, the west hills, the south
-- woods, the lake shore, the mountain pass) what client/Farmland draws near the player: the
-- countryside's rocks, shrubs and stands of trees (FarmProps.cell) and the ground cover
-- (GroundCover.cell).
AREAS.country = {
	pieces = function()
		local OldRoad = emu.require(RS.Shared.OldRoad)
		local FarmProps = emu.require(RS.Shared.FarmProps)
		local GroundCover = emu.require(RS.Shared.GroundCover)
		local season = "winter"
		local out = {}
		for _, p in OldRoad.pieces(season) do
			table.insert(out, p)
		end
		local spots = { { -3600, -3640 }, { -4100, 300 }, { 600, 4050 }, { 4000, 600 }, { 300, -4100 } }
		local seenF, seenG = {}, {}
		for _, at in spots do
			local FC = FarmProps.CELL
			for ix = math.floor((at[1] - 200) / FC), math.floor((at[1] + 200) / FC) do
				for iz = math.floor((at[2] - 200) / FC), math.floor((at[2] + 200) / FC) do
					local key = `{ix},{iz}`
					if not seenF[key] then
						seenF[key] = true
						framed((FarmProps.cell(Landscape, ix, iz, season)), out, 0, 0, 0, 0)
					end
				end
			end
			local GC = GroundCover.CELL
			for ix = math.floor((at[1] - 150) / GC), math.floor((at[1] + 150) / GC) do
				for iz = math.floor((at[2] - 150) / GC), math.floor((at[2] + 150) / GC) do
					local key = `{ix},{iz}`
					if not seenG[key] then
						seenG[key] = true
						framed(GroundCover.cell(ix, iz, season), out, 0, 0, 0, 0)
					end
				end
			end
		end
		return out
	end,
}

-- Dr. Rae's Storm Center on the Farm Loop (shared/StormCenter), in winter, on its level lot as
-- client/Farmland draws it (its frame: u along the road, v into the country).
AREAS.stormcenter = {
	pieces = function()
		local Storms = emu.require(RS.Shared.Storms)
		local StormCenter = emu.require(RS.Shared.StormCenter)
		local C = Storms.CENTER
		local yaw = math.atan2(-C.az, C.ax)
		local near = {}
		for _, p in StormCenter.pieces("winter", function(u, v)
			local x, z = C.x + C.ax * u - C.az * v, C.z + C.az * u + C.ax * v
			return Landscape.sample(x, z).h - C.y
		end) do
			-- (Its far-off stand-ins, "mid", are never drawn with the near pieces.)
			if p.lod ~= "mid" then
				table.insert(near, p)
			end
		end
		local out = {}
		framed(near, out, C.x, C.y, C.z, yaw)
		return out
	end,
}

-- Line Zero's two buildings (shared/LostCarriage behind Wildflower Farm, shared/SignalBox beside the
-- highway), in winter, as client/Farmland draws them.
AREAS.linezero = {
	pieces = function()
		local out = {}
		local function put(mod, S, ground)
			local c, s = math.cos(S.yaw), math.sin(S.yaw)
			local near = {}
			for _, p in mod.pieces("winter", function(u, v)
				return ground.sample(S.x + u * c + v * s, S.z - u * s + v * c).h - S.y
			end) do
				if p.lod ~= "mid" then
					table.insert(near, p)
				end
			end
			local from = #out
			framed(near, out, S.x, S.y, S.z, S.yaw)
			for i = from + 1, #out do
				out[i].floorAt = ground.sample(out[i].x, out[i].z).h
			end
		end
		local LostCarriage, SignalBox = emu.require(RS.Shared.LostCarriage), emu.require(RS.Shared.SignalBox)
		put(LostCarriage, LostCarriage.SITE, Landscape)
		put(SignalBox, SignalBox.site(), emu.require(RS.Shared.MetroEdge))
		return out
	end,
}

-- Velora's suburbs: three stretches of the street (a gate and the homes by it in winter, a corner in
-- summer, the roadside stop's end in spring) with every yard, green and fence along them
-- (shared/SuburbStreets, shared/SuburbYards).
AREAS.suburbs = {
	pieces = function()
		local Edge = emu.require(RS.Shared.MetroEdge)
		local Metro = emu.require(RS.Shared.Metro)
		local Streets, Yards = emu.require(RS.Shared.SuburbStreets), emu.require(RS.Shared.SuburbYards)
		local out = {}
		-- (Stretches apart: side by side, one season's end fence post stood in the other's.)
		for _, a in { { "winter", 600, 1500, 9000, 9400 }, { "summer", 3000, 3800, 9000, 10000 }, { "spring", 200, 535, 9000, 9400 } } do
			local function inside(x, z)
				local u, v = Metro.toCity(x, z)
				return u > a[2] and u < a[3] and v > a[4] and v < a[5]
			end
			local ground = {}
			for _, p in Streets.fixed(Edge, a[1]) do
				if inside(p.x, p.z) then
					p.u, p.v = p.x, p.z
					table.insert(ground, p)
				end
			end
			framed(ground, out, 0, 0, 0, 0)
			for _, list in { Streets.paint(Edge), Yards.spots(Edge, a[1]) } do
				for _, s in list do
					if inside(s.x, s.z) then
						local from = #out
						framed(s.make(), out, s.x, s.y - 0.6, s.z, s.yaw)
						for i = from + 1, #out do
							out[i].floorAt = s.y
						end
					end
				end
			end
		end
		return out
	end,
}

-- Station 13's five rooms (shared/StationRooms, client/StationThirteen), far under the land.
AREAS.station13 = {
	pieces = function()
		local Rooms = emu.require(RS.Shared.StationRooms)
		local out = {}
		for id, r in Rooms.ROOMS do
			framed(Rooms.pieces(id), out, r.x, r.y, r.z, 0)
		end
		return out
	end,
}

-- The shared world the server builds (server/World): the Hub plaza and its booths, the world
-- roads, signposts, plot fences and meadow, the stunt park, Motor Row, the Raceway.
AREAS.world = {
	floor = 0,
	build = function()
		local SSS = game:GetService("ServerScriptService")
		local TownView = emu.require(SSS.Server.TownView)
		local World = emu.require(SSS.Server.World)
		TownView.sharedGround = true
		return World.build(game.Workspace, TownView.MEADOW, function(p)
			TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
		end, TownView.GRASS)
	end,
}

-- The Cartopia Raceway (shared/Raceway): what the server builds (gantry, board, podium) and what
-- every client draws (client/Raceway: track, pit lane, pit building, stands, stadium, paddock),
-- every tier but the far one (only drawn from over 1,500 studs away, never with the rest).
AREAS.raceway = {
	-- (Its pieces are plain Parts in each cell's Model: not the web game's mesh models.)
	plainParts = true,
	build = function()
		local SSS = game:GetService("ServerScriptService")
		local R = emu.require(RS.Shared.Raceway)
		local SRaceway = emu.require(SSS.Server.Raceway)
		local function TW(x, z)
			local wx, wz = R.toWorld(x, z)
			return Vector3.new(wx, R.worldY(10), wz)
		end
		local folder = Instance.new("Folder")
		folder.Name = "RacewayAudit"
		folder.Parent = game.Workspace
		SRaceway.build(folder)
		local step = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.Raceway).attach()
		for i = 1, #R.PATH, 30 do
			step(TW(R.PATH[i][1], R.PATH[i][2]), true)
		end
		local I = R.INSIDE
		for _, at in { { R.PODIUM.x, R.PODIUM.z }, { R.GATE.x, I.z0 }, { R.GRANDSTAND.x0, (R.GRANDSTAND.z0 + R.GRANDSTAND.z1) / 2 }, { I.x0, I.z0 }, { I.x1, I.z1 }, { I.x0, I.z1 }, { I.x1, I.z0 }, { (I.x0 + I.x1) / 2, I.z0 }, { (I.x0 + I.x1) / 2, I.z1 }, { I.x0, (I.z0 + I.z1) / 2 }, { I.x1, (I.z0 + I.z1) / 2 } } do
			step(TW(at[1], at[2]), true)
		end
		Emu.resumeWaits()
		local drawn = game.Workspace:FindFirstChild("Raceway")
		for _, m in drawn:GetChildren() do
			if string.match(m.Name, "/far$") then
				m:Destroy()
			end
		end
		drawn.Parent = folder
		return folder
	end,
}

-- The Endless Depths (shared/Depths, shared/DepthsLook): the seal over the way down and one run's
-- floors, five floors of every look (shared/Depths.THEMES: a look added there is audited too, and
-- each band's camp floor with it), each floor in its own lane so floors never meet. Their floor is
-- the floor's own (deep under the hills).
AREAS.depths = {
	pieces = function()
		local D = emu.require(RS.Shared.Depths)
		local Look = emu.require(RS.Shared.DepthsLook)
		local out = {}
		for _, p in Look.seal() do
			table.insert(out, p)
		end
		local n = #D.THEMES * D.CAMP_EVERY
		for k = 1, n do
			local fl = D.floor(1, k, (k - 1) % D.LANES + 1)
			-- (More floors than lanes: each further round of them well clear of the last.)
			local over = math.floor((k - 1) / D.LANES) * 6000
			for _, p in Look.pieces(fl) do
				if p.n == "Star" then
					continue -- (Points of light in the Void's sky, not props.)
				end
				p.x += over
				-- (Adrift on purpose: the Void's rocks, stars and orreries.)
				p.floorAt = if p.hover then p.y else D.Y + (if p.n == "PitFloor" or string.find(p.n or "", "^Pit") then -20 else 0)
				table.insert(out, p)
			end
		end
		return out
	end,
}

-- Mango Key (shared/Island*): what client/Farmland draws there (the Coast Road, Port Sol's shops,
-- street, promenade, square and pier, the coast's palms, walls, signs and lookout) and the Sunbird
-- moored at the pier. Every shared module named Island<Something> with a spots() is taken, so a
-- new part of the island is audited as soon as it's added. Ground: the island's own (Island.sample).
AREAS.island = {
	pieces = function()
		local Island = emu.require(RS.Shared.Island)
		local SINK = emu.require(RS.Shared.FarmProps).SINK
		local lists = { Island.roadSpots() }
		local names = {}
		for _, m in RS.Shared:GetChildren() do
			if m:IsA("ModuleScript") and string.match(m.Name, "^Island%u") then
				table.insert(names, m.Name)
			end
		end
		table.sort(names)
		for _, name in names do
			local M = emu.require(RS.Shared[name])
			if type(M) == "table" and type(M.spots) == "function" then
				table.insert(lists, M.spots("summer"))
			end
		end
		local out = {}
		for _, list in lists do
			for _, s in list do
				local made = if s.make then s.make() else s.pieces
				local n = #out
				framed(made or {}, out, s.x, s.y - SINK, s.z, s.yaw or 0)
				for i = n + 1, #out do
					local q = out[i]
					q.floorAt = math.max(Island.sample(q.x, q.z).h, Island.WATER)
				end
			end
		end
		local Town = emu.require(RS.Shared.IslandTown)
		local Sunbird = emu.require(RS.Shared.Sunbird)
		local b = Town.berth()
		local drop = -(Town.FLOOR - Island.WATER - Sunbird.DECK) - 0.45
		local ship = {}
		for _, p in Sunbird.pieces("down", 6, drop) do
			-- (Its far shape is never drawn with the near one: client/Island leaves it out.)
			if not p.who and p.lod ~= "mid" then
				table.insert(ship, p)
			end
		end
		local n = #out
		framed(ship, out, b.x, Island.WATER, b.z, b.yaw)
		for i = n + 1, #out do
			out[i].floorAt = Island.WATER - 4
		end
		return out
	end,
}

-- Grimsworth Manor (shared/Mansion, shared/MansionRooms): the grounds, graveyard, crypt and the
-- house's outside, every room, and the cellar and garage under the hill. Ground: the hills' own
-- (the manor's pad), the deep rooms' floor down there.
AREAS.manor = {
	pieces = function()
		local Mansion = emu.require(RS.Shared.Mansion)
		local Rooms = emu.require(RS.Shared.MansionRooms)
		local Landscape = emu.require(RS.Shared.Landscape)
		local _, deepY = Mansion.W(0, Rooms.DEEP, 0)
		local out = {}
		for _, list in { Mansion.outside(), Rooms.pieces(), Rooms.deepPieces() } do
			for _, p in list do
				p.floorAt = if Rooms.deep(p.x, p.y, p.z) then deepY else Landscape.sample(p.x, p.z).h
				table.insert(out, p)
			end
		end
		return out
	end,
}

-- The Sundown Badlands (shared/Desert*): what client/Farmland draws there. Every shared module
-- named Desert<Something> with a spots() is taken, so a new part of the desert is audited as soon
-- as it's added. Ground: the desert's own (Desert.sample).
AREAS.desert = {
	pieces = function()
		local Desert = emu.require(RS.Shared.Desert)
		local SINK = emu.require(RS.Shared.FarmProps).SINK
		local names = {}
		for _, m in RS.Shared:GetChildren() do
			if m:IsA("ModuleScript") and string.match(m.Name, "^Desert%u") then
				table.insert(names, m.Name)
			end
		end
		table.sort(names)
		local out = {}
		for _, name in names do
			local M = emu.require(RS.Shared[name])
			if type(M) == "table" and type(M.spots) == "function" then
				for _, s in M.spots("winter") do
					local made = if s.make then s.make() else s.pieces
					local n = #out
					framed(made or {}, out, s.x, s.y - SINK, s.z, s.yaw or 0)
					for i = n + 1, #out do
						local q = out[i]
						q.floorAt = Desert.sample(q.x, q.z).h
					end
				end
			end
		end
		return out
	end,
}

-- Velora in 1955 (shared/PastTown): its streets, shops, houses and places as client/Farmland draws
-- them, on their own flat ground.
AREAS.past = {
	pieces = function()
		local Past = emu.require(RS.Shared.Past)
		local SINK = emu.require(RS.Shared.FarmProps).SINK
		local out = {}
		for _, s in emu.require(RS.Shared.PastTown).spots() do
			if s.kind ~= "hill" then
				local n = #out
				framed(s.make(), out, s.x, s.y - SINK, s.z, s.yaw or 0)
				for i = n + 1, #out do
					out[i].floorAt = Past.Y
				end
			end
		end
		return out
	end,
}

-- Fathom, the town on the sea floor (shared/FathomTown), and the mouth of its tunnel in the
-- Seaport's yard with the toll machine (shared/FathomGate), each on its own ground.
for name, module in { fathom = "FathomTown", fathomgate = "FathomGate" } do
	AREAS[name] = {
		pieces = function()
			local Fathom = emu.require(RS.Shared.Fathom)
			Fathom.OPEN = true
			local floor = if name == "fathom" then Fathom.Y else emu.require(RS.Shared.FathomGate).Y
			local SINK = emu.require(RS.Shared.FarmProps).SINK
			local out = {}
			for _, s in emu.require(RS.Shared[module]).spots() do
				local n = #out
				framed(if s.make then s.make() else s.pieces, out, s.x, s.y - SINK, s.z, s.yaw or 0)
				for i = n + 1, #out do
					out[i].floorAt = floor
				end
			end
			return out
		end,
	}
end

-- What client/FathomTrench, FathomSleeper and FathomEscape put up for a player on their own (one maze of
-- the Trench, the Sleeper's cavern, the old tunnel lit and unlit with all that's fallen in it), each on
-- flat ground of its own; and where the tunnel comes up on Mango Key (shared/FathomExit).
AREAS.fathomrooms = {
	pieces = function()
		local Trench, Sleeper, Escape = emu.require(RS.Shared.FathomTrench), emu.require(RS.Shared.FathomSleeper), emu.require(RS.Shared.FathomEscape)
		local out = {}
		local function add(list, x, y, z, yaw, floor)
			local n = #out
			framed(list, out, x, y, z, yaw or 0)
			for i = n + 1, #out do
				out[i].floorAt = floor or 0
			end
		end
		local m = Trench.maze(7)
		for i, w in Trench.walls(m) do
			add(Trench.wall(i), w.a, 0, w.b, if w.turned then math.pi / 2 else 0)
		end
		for i, e in Trench.ends(m) do
			local a, b = Trench.at(e.cell)
			add(Trench.end_(i), a, 0, b, math.atan2(-Trench.STEP[e.way][1], -Trench.STEP[e.way][2]))
		end
		local sa, sb = Trench.at(m.start)
		add(Trench.landing(), sa, 0, sb)
		local ga, gb = Trench.at(m.gear)
		add(Trench.gearStand(), ga, 0, gb)
		local S = 3000
		add(Sleeper.cavern(), S, 0, 0)
		add(Sleeper.body(), S + Sleeper.AT.a, 0, Sleeper.AT.b)
		add(Sleeper.landing(), S + Sleeper.START.a, 0, Sleeper.START.b)
		add(Sleeper.switch(), S + Sleeper.SWITCH.a, 0, Sleeper.SWITCH.b, math.pi / 2)
		-- (Straight, one length after another: the climb itself is tests/fathomend's.)
		for k, lit in { false, true } do
			local x = 6000 + k * 200
			for i = 0, #Escape.BLOCKS * 2 do
				add(Escape.bay(i, lit), x, 0, -i * Escape.STEP)
			end
			add(Escape.frame(k, lit), x, 0, 12)
		end
		-- (On the length with no puddles: in the tunnel itself none lies under one of these.)
		for i, q in Escape.BLOCKS do
			add(Escape.block(q), 6400, 0, -(i * 2 - 1) * Escape.STEP)
		end
		local Exit = emu.require(RS.Shared.FathomExit)
		for _, s in Exit.all() do
			add(s.make(), s.x, s.y - 0.6, s.z, s.yaw or 0, s.y - 0.6)
		end
		return out
	end,
}
-- Blackgull Prison's island and its road under the sea fog (shared/PrisonPlaces), and the rooms
-- below it (shared/PrisonDeep), each where it hangs under the island.
AREAS.blackgull = {
	pieces = function()
		local Gull = emu.require(RS.Shared.Blackgull)
		local SINK = emu.require(RS.Shared.FarmProps).SINK
		local out = {}
		for _, s in emu.require(RS.Shared.PrisonPlaces).spots() do
			local n = #out
			local near = {}
			for _, p in s.make() do
				-- (Its far-off stand-ins, "mid", are never drawn with the near pieces; the road's are all it has.)
				if p.lod ~= "mid" or s.kind == "tideroad" then
					table.insert(near, p)
				end
			end
			framed(near, out, s.x, s.y - SINK, s.z, s.yaw or 0)
			for i = n + 1, #out do
				out[i].floorAt = Gull.sample(out[i].x, out[i].z).h
			end
		end
		return out
	end,
}
AREAS.prison = {
	pieces = function()
		local Deep = emu.require(RS.Shared.PrisonDeep)
		local out = {}
		for id, r in Deep.ROOMS do
			framed(if id == "lockdown" then Deep.lockPieces(7) else Deep.PIECES[id](), out, r.x, r.y, r.z, 0)
		end
		return out
	end,
}

-- Canary Deep's rooms (shared/MineRooms, MineDeep), each where it lies under the west cliffs, with a
-- fork of the Deep Line standing in its cave; and what stands at its mouth in the quarry (MineGate).
AREAS.mine = {
	pieces = function()
		local Mine, Rooms = emu.require(RS.Shared.Mine), emu.require(RS.Shared.MineRooms)
		local out = {}
		for id, r in Mine.ROOMS do
			-- (Not the dark all round it: nothing touches that.)
			local list = {}
			for _, p in Rooms.pieces(id) do
				if p.n ~= "Backing" then
					table.insert(list, p)
				end
			end
			framed(list, out, r.x, r.y, r.z, 0)
		end
		local D = Mine.ROOMS.deep
		framed(emu.require(RS.Shared.MineDeep).fork(Mine.fork(7, 3, 2)), out, D.x, D.y, D.z, 0)
		return out
	end,
}
-- Its ride out, a stretch at a time (never drawn with the rooms: it climbs through where they lie).
AREAS.mineclimb = {
	pieces = function()
		local C, Deep = emu.require(RS.Shared.Mine).ROOMS.climb, emu.require(RS.Shared.MineDeep)
		local out = {}
		for k = 1, Deep.CHUNKS do
			framed(Deep.chunk(k), out, C.x, C.y, C.z, 0)
		end
		return out
	end,
}
AREAS.minegate = {
	pieces = function()
		local C, Farm = emu.require(RS.Shared.Mine).CAMP, emu.require(RS.Shared.FarmProps)
		local out = {}
		framed(Farm.camp("quarry", "Old Granite Quarry", 1), out, C.x, C.y, C.z, -math.pi / 2)
		framed(emu.require(RS.Shared.MineGate).pieces(true, true), out, C.x, C.y, C.z, -math.pi / 2)
		for _, p in out do
			p.floorAt = C.y
		end
		return out
	end,
}

-- The Old Town park's own things in today's Velora (shared/OldTown), as a player who's solved the
-- 1955 mystery sees it, and (oldtownbefore) as everyone else does, on its lawn.
for name, marks in { oldtown = "home,neon2,oak,name", oldtownbefore = "" } do
	AREAS[name] = {
		pieces = function()
			local Past, Park = emu.require(RS.Shared.Past), emu.require(RS.Shared.OldTown)
			emu.require(RS.Shared.PastMarks).set(marks, "PLAYERNAME")
			Past.OPEN = true
			local out = {}
			local _, lawn = Park.world(0, 0)
			for _, s in Park.spots() do
				local n = #out
				framed(s.make(), out, s.x, s.y - emu.require(RS.Shared.FarmProps).SINK, s.z, s.yaw)
				for i = n + 1, #out do
					out[i].floorAt = lawn
				end
			end
			return out
		end,
	}
end

-- Snowcrest Peaks (shared/Snowcrest, shared/SnowTown, shared/SnowPlaces): what client/Farmland draws
-- in Alpenglow Village, Peak Fuel and the places round the valley. Ground: the resort's own (Snowcrest.sample). (The pinewoods are the towns'
-- own pine models: not pieces.)
AREAS.snow = {
	pieces = function()
		local Snowcrest = emu.require(RS.Shared.Snowcrest)
		local SnowTown = emu.require(RS.Shared.SnowTown)
		local SINK = emu.require(RS.Shared.FarmProps).SINK
		local out = {}
		local spots = SnowTown.spots("winter")
		for _, from in { "SnowPlaces", "SnowLifts", "SnowSlopes", "IceRaces", "SnowLake", "SnowLeapSite", "ValePlaces" } do
			for _, s in emu.require(RS.Shared[from]).spots() do
				table.insert(spots, s)
			end
		end
		for _, s in spots do
			local made = if s.make then s.make() else s.pieces
			local n = #out
			framed(made or {}, out, s.x, s.y - SINK, s.z, s.yaw or 0)
			for i = n + 1, #out do
				local q = out[i]
				q.floorAt = Snowcrest.sample(q.x, q.z).h
			end
		end
		return out
	end,
}

-- Halloran's Lab (shared/CliffHall): the hall and the chambers (LabRooms).
AREAS.clifflab = {
	pieces = function()
		local Hall = emu.require(RS.Shared.CliffHall)
		local Rooms = emu.require(RS.Shared.LabRooms)
		local out = {}
		-- (Each in its own frame, stood well apart. Rock and steel all round, so a piece counts as
		-- standing on its room's lowest one.)
		for k, id in { "hall", "feather", "magnet", "bounce", "phase", "flip", "run" } do
			local list = if id == "hall" then Hall.all() else Rooms.pieces(id)
			local n = #out
			framed(list, out, k * 3000, 0, 0, 0)
			local low = math.huge
			for m = n + 1, #out do
				low = math.min(low, out[m].y - out[m].h / 2)
			end
			for m = n + 1, #out do
				out[m].floorAt = low
			end
		end
		return out
	end,
}
-- The Ember Forge's rooms under Mount Ember (shared/ForgeRooms: the pieces that never move).
AREAS.forge = {
	pieces = function()
		local Rooms = emu.require(RS.Shared.ForgeRooms)
		local out = {}
		for id, r in Rooms.ROOMS do
			framed(Rooms.pieces(id, 7), out, r.x, r.y, r.z, 0)
		end
		return out
	end,
}
-- The Lost Valley (shared/LostValley, ValleyPlaces), and the Temple of the Stone Serpent's rooms far
-- under it (shared/SerpentRooms: the pieces that never move). Ground: the valley's own; the rooms
-- are closed hollows with none.
AREAS.valley = {
	pieces = function()
		local Valley = emu.require(RS.Shared.LostValley)
		local SINK = emu.require(RS.Shared.FarmProps).SINK
		local out = {}
		for _, s in emu.require(RS.Shared.ValleyPlaces).spots() do
			local n = #out
			framed(s.make(), out, s.x, s.y - SINK, s.z, s.yaw or 0)
			for i = n + 1, #out do
				local q = out[i]
				q.floorAt = Valley.sample(q.x, q.z).h
			end
		end
		return out
	end,
}
AREAS.serpent = {
	pieces = function()
		local Rooms = emu.require(RS.Shared.SerpentRooms)
		local out = {}
		for id, r in Rooms.ROOMS do
			framed(Rooms.pieces(id), out, r.x, r.y, r.z, 0)
		end
		return out
	end,
}

-- A grown town (server/TownView: roads, lawns, square, the buildings of the showcase town, its
-- cars) with the countryside the client draws round it (client/Countryside).
AREAS.town = {
	floor = 0,
	build = function()
		local SSS = game:GetService("ServerScriptService")
		local Js = emu.require(RS.Shared.Game.__js)
		local NOW = 1760000000000
		Js.setClock(function()
			return NOW
		end)
		local store = emu.require(RS.Shared.Game.store)
		local Towns = emu.require(SSS.Server.Towns)
		local TownView = emu.require(SSS.Server.TownView)
		local towns = Towns.new(store, function()
			return NOW
		end)
		towns:open(1, nil)
		local town = serde.decode("json", fs.readFile("tools/emulate/showcase-town.json"))
		towns:_with(1, function()
			store.useGame.setState({ level = 60, buildings = town.buildings })
		end)
		local save = towns:snapshot(1).save
		local folder = Instance.new("Folder")
		folder.Name = "Towns"
		folder.Parent = game.Workspace
		TownView.new(folder, "Player1", Vector3.new(0, 0, 0), 1, function() end):render(save)
		local Countryside = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.Countryside)
		local drawn = false
		coroutine.resume(coroutine.create(function()
			Countryside.draw(Vector3.new(0, 0, 0), folder)(save)
			drawn = true
		end))
		for _ = 1, 2000 do
			if drawn then
				break
			end
			Emu.resumeWaits()
		end
		return folder
	end,
}

-- Every merged home's and shop's own design (shared/Models/Grand), small and large, early and grown,
-- each on its own lot in a row. (A flat roof level with its parapet flickered on every one, and
-- side windows sat inside the walls, for as long as only the showcase town was looked at.)
AREAS.merged = {
	floor = 0,
	plainParts = true,
	build = function()
		local data = emu.require(RS.Shared.Game.data)
		local Grand = emu.require(RS.Shared.Models.Grand)
		local folder = Instance.new("Folder")
		folder.Name = "Merged"
		folder.Parent = game.Workspace
		local x = 0
		for _, def in data.BUILDINGS do
			for _, k in { 2, 4 } do
				local w, d = def.w * k * 20, def.h * k * 20
				for _, level in { 1, 7 } do
					local m = Grand.build(def, level, w, d, data.levelName(def, level), 0)
					if m then
						m.Name = `{def.id}{k}x{k}L{level}`
						m:PivotTo(CFrame.new(x + w / 2, 0.2, 0))
						m.Parent = folder
						x += w + 60
					end
				end
			end
		end
		return folder
	end,
}

local spec = AREAS[area]
assert(spec, `unknown area {area}`)
local function hex(c)
	return string.lower(string.gsub(c or "#999999", "#", ""))
end
-- The ground's height under a part (Terrain isn't built here): for telling a piece standing on
-- the hills from one hanging in the air.
local function withGround(q)
	-- (A piece standing on a deck the sampler doesn't know, the highway's: its own floor.)
	if q.floorAt then
		q.ground = q.floorAt
		q.floorAt = nil
		return q
	end
	local ok, smp = pcall(Landscape.sample, q.cf[1], q.cf[3])
	if not (ok and smp) then
		-- (Exactly on the world's middle the sampler has no answer: a hair off it.)
		ok, smp = pcall(Landscape.sample, q.cf[1] + 0.5, q.cf[3] + 0.5)
	end
	q.ground = if ok and smp then smp.h else nil
	if spec.floor and (q.ground == nil or q.ground < spec.floor) then
		-- (The shared world's paving, pads and roads are laid at y = 0, over the meadow.)
		q.ground = spec.floor
	end
	return q
end
if spec.pieces then
	local parts = {}
	for i, p in spec.pieces() do
		if (p.t or 0) < 1 and p.w and p.h and p.d then
			local r = p.r or { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
			table.insert(parts, withGround({
				name = `{area}.{p.n or p.name or p.tag or p.s or "Part"}#{i}`,
				shape = if p.s == "Egg" then "Ball" elseif p.s == "Truss" then "Block" elseif p.s == "Mesh" then "mesh" else (p.s or "Block"),
				size = { p.w, p.h, p.d },
				cf = { p.x, p.y, p.z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9] },
				color = hex(p.c),
				material = p.m or "SmoothPlastic",
				transparency = p.t or 0,
				tier = p.tier,
				floorAt = p.floorAt,
				-- Its lettering, as client/Farmland draws it on the front, for pictures of the area
				-- (render.mjs): a sign drawn blank in a preview looks like a default sign.
				text = if type(p.text) == "string" then { text = p.text, face = p.textFace or "Front", both = p.both, fg = hex(p.tc or "#ffffff"), bg = hex(p.c), font = p.font or "LuckiestGuy", stroke = if p.ts == "none" then nil else hex(p.ts or "#0d1b2a") } else nil,
			}))
		end
	end
	print(`{area}: {#parts} parts from its pieces`)
	fs.writeDir(string.match(out, "^(.*)/[^/]*$") or ".")
	fs.writeFile(out, serde.encode("json", { area = area, parts = parts }))
	return
end

if spec.build then
	for _, d in game.Workspace:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("AuditSkip", true)
		end
	end
	local made = spec.build()
	local parts = {}
	for _, d in made:GetDescendants() do
		-- (Parts parked far under the world, such as the crowd's unused flags, aren't drawn.)
		if d:IsA("BasePart") and d.Transparency < 1 and d.CFrame.Y > -5000 then
			local ok, q = pcall(Gui.partOf, d)
			if not ok then
				local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = d.CFrame:GetComponents()
				q = { shape = "Block", name = d:GetFullName(), cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }, size = { d.Size.X, d.Size.Y, d.Size.Z }, color = d.Color:ToHex(), transparency = d.Transparency, material = "Metal" }
			end
			withGround(q)
			if tonumber(d.Name) or (not spec.plainParts and d.Name == "Part" and d.Parent and d.Parent:IsA("Model")) then
				q.model = d.Parent.Name
			end
			table.insert(parts, q)
		end
	end
	print(`{area}: {#parts} parts built`)
	fs.writeDir(string.match(out, "^(.*)/[^/]*$") or ".")
	fs.writeFile(out, serde.encode("json", { area = area, parts = parts }))
	return
end

for k, v in spec.attrs or {} do
	player:SetAttribute(k, v)
end

-- (What the emulator's place has already, such as its baseplate, isn't the place's.)
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") then
		d:SetAttribute("AuditSkip", true)
	end
end

local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local mod = emu.require(Client[spec.client])
mod.start()
for _ = 1, 5 do
	Emu.resumeWaits()
end

local function stepFrames(n)
	for _ = 1, n do
		for _, c in Emu.frames do
			if c.on then
				local ok, err = pcall(c.fn, 0.2)
				if not ok and process.env.VERBOSE then
					print("frame error:", err)
				end
			end
		end
		if mod.step then
			pcall(mod.step, 0.2)
		end
		Emu.resumeWaits()
	end
end

-- Each part once (where it first stood: a rat or a swinging lamp counts once, not at every stop),
-- and a part built again at a later stop (the same name, place and size) once too.
local parts, seen, stops = {}, {}, 0
local function collect(): number
	local added = 0
	for _, d in game.Workspace:GetDescendants() do
		-- (Nor are parts parked far under the world: an animal made this frame waits there till it's
		-- first posed. It's looked at once it's been put in its place.)
		if d:IsA("BasePart") and d.Transparency < 1 and d.CFrame.Y > -5000 and not d:GetAttribute("AuditSkip") and not d:GetAttribute("AuditSeen") and not d:IsDescendantOf(character) and not d:IsDescendantOf(world) then
			d:SetAttribute("AuditSeen", true)
			local p = d.CFrame.Position
			local key = string.format("%s|%.1f|%.1f|%.1f|%.2f", d.Name, p.X, p.Y, p.Z, d.Size.Magnitude)
			if not seen[key] then
				seen[key] = true
				added += 1
				local ok, made = pcall(Gui.partOf, d)
				if not ok then
					-- (A truss or another part with no Shape: its box.)
					local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = d.CFrame:GetComponents()
					made = { shape = "Block", name = d:GetFullName(), cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }, size = { d.Size.X, d.Size.Y, d.Size.Z }, color = d.Color:ToHex(), transparency = d.Transparency, material = "Metal" }
				end
				local q = withGround(made)
				-- A part of one of the web game's models (shared/Models/Builder names its parts by
				-- number): drawn as a mesh in the game, so its box here isn't what players see.
				if tonumber(d.Name) or (d.Name == "Part" and d.Parent and d.Parent:IsA("Model")) then
					q.model = d.Parent.Name
				end
				table.insert(parts, q)
			end
		end
	end
	return added
end
for _, w in spec.walk() do
	local at = Vector3.new(w[1], w[2], w[3])
	root.CFrame = CFrame.new(at)
	root.Position = at -- (stored too: Lune doesn't work Position out from the CFrame)
	if cam then
		cam.CFrame = CFrame.lookAt(at + Vector3.new(0, 4, 0), Vector3.new(w[4] or w[1] + 10, w[2], w[5] or w[3]))
	end
	-- (Stepped until a few rounds build nothing new: builds go a few hundred parts a frame.)
	local quiet = 0
	for _ = 1, 40 do
		stepFrames(4)
		quiet = if collect() == 0 then quiet + 1 else 0
		if quiet >= 3 then
			break
		end
	end
	stops += 1
end
print(`{area}: {#parts} parts from {stops} stops`)
fs.writeDir(string.match(out, "^(.*)/[^/]*$") or ".")
fs.writeFile(out, serde.encode("json", { area = area, parts = parts }))
