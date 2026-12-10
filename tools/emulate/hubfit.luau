--!nocheck
-- Checks that everything on the hub's square fits (2026-12-09, when the square shrank from 520 to
-- 320 across): builds the shared world (server/World + shared/HubPlaza, the Lucky Roll machine,
-- the Trading Post), the Hall of Fame (client/WorldLife), the Crate Carousel (client/TownSquare)
-- and the snowball forts, then checks
--
--   - inside: no solid part reaches past the square's edge (it would float over the meadow, or
--     stand on a spoke road),
--   - apart: the stalls, stages, booths, arches, fountain, flower beds, forts and Hall of Fame
--     don't overlap each other, nor the lamps, benches, bins, banner poles and tree trunks,
--   - keys: the hub's Golden Keys sit by what their hints say, out of every solid part.
--
--   lune run tools/emulate/hubfit.luau build/place.rbxl
--
-- Exits 1 and lists the problems if anything is wrong.

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Vector3, Enum = roblox.Vector3, roblox.Enum

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local GoldenKeys = emu.require(RS.Shared.GoldenKeys)
local HubEvents = emu.require(RS.Shared.HubEvents)
local Builder = emu.require(RS.Shared.Models.Builder)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)

TownView.sharedGround = true
local world = World.build(game.Workspace, TownView.MEADOW, nil, TownView.GRASS)
local hub = world.Hub
local top = hub.Square.CFrame.Position.Y + hub.Square.Size.Y / 2
HubEvents.buildForts(hub, top + 0.8, "summer").Parent = hub

local player = roblox.Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
local WorldLife = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.WorldLife)
pcall(Builder.useLibrary, 1)
WorldLife.attach(world)(0.1, Vector3.new(0, 60, 300), nil)
local fame = game.Workspace:FindFirstChild("HallOfFame", true)
assert(fame, "no Hall of Fame")
-- The Crate Carousel (client/TownSquare, at shared/TownSquare.hubCrates since 2026-12-10).
local TownSquareView = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.TownSquare)
local Square = emu.require(RS.Shared.TownSquare)
TownSquareView.preview(Square.hubCrates(), hub, 0)

local HALF = World.HUB / 2
local problems = {}
local function problem(s: string)
	table.insert(problems, s)
end

-- A part's footprint on the ground: { x0, x1, z0, z1 } (its turned box's corners), and for an
-- upright cylinder or a ball, the circle { x, z, r } too; and its top (y).
local function footprint(p)
	local cf, s = p.CFrame, p.Size / 2
	local x0, x1, z0, z1, y1 = math.huge, -math.huge, math.huge, -math.huge, -math.huge
	for _, dx in { -1, 1 } do
		for _, dy in { -1, 1 } do
			for _, dz in { -1, 1 } do
				local c = cf * Vector3.new(dx * s.X, dy * s.Y, dz * s.Z)
				x0, x1 = math.min(x0, c.X), math.max(x1, c.X)
				z0, z1 = math.min(z0, c.Z), math.max(z1, c.Z)
				y1 = math.max(y1, c.Y)
			end
		end
	end
	local circle = nil
	local pos = cf.Position
	if p.Shape == Enum.PartType.Ball then
		circle = { pos.X, pos.Z, s.X }
	elseif p.Shape == Enum.PartType.Cylinder and math.abs(cf.RightVector.Y) > 0.99 then
		circle = { pos.X, pos.Z, math.min(s.Y, s.Z) }
		y1 = pos.Y + s.X
	end
	return { x0, x1, z0, z1 }, circle, y1
end

local function overlaps(a, b, gap: number): boolean
	local A, B = a.box, b.box
	if not (A[1] < B[2] - gap and B[1] < A[2] - gap and A[3] < B[4] - gap and B[3] < A[4] - gap) then
		return false
	end
	local ca, cb = a.circle, b.circle
	if ca and cb then
		return (ca[1] - cb[1]) ^ 2 + (ca[2] - cb[2]) ^ 2 < (ca[3] + cb[3] - gap) ^ 2
	end
	local c, box = ca or cb, if ca then B else A
	if c then
		-- The box's nearest point to the circle's middle.
		local nx, nz = math.clamp(c[1], box[1], box[2]), math.clamp(c[2], box[3], box[4])
		return (nx - c[1]) ^ 2 + (nz - c[2]) ^ 2 < (c[3] - gap) ^ 2
	end
	return true
end

local function solid(p): boolean
	-- Something to bump into: collides and can be seen.
	return p:IsA("BasePart") and p.CanCollide and p.Transparency < 1
end

-- What each solid part belongs to: one of the features (a model of its own), or a loose prop.
local FEATURES = { Arch = true, Fountain = true, Planter = true, ShowStage = true, ServerStage = true, Centrepiece = true, Forts = true, LuckyRoll = true, TradingPost = true, HallOfFame = true, CrateCarousel = true }
local function owner(p): (string, Instance?)
	local a = p.Parent
	while a and a ~= hub and a ~= game.Workspace do
		if FEATURES[a.Name] or (a:IsA("Model") and a.Parent and a.Parent.Name == "Plaza" and a.Name ~= "Plaza") then
			return a.Name, a
		end
		a = a.Parent
	end
	return "loose:" .. p.Name, nil
end

local items = {}
local function add(root)
	for _, p in root:GetDescendants() do
		if solid(p) then
			local box, circle, y1 = footprint(p)
			-- (Only what stands up off the paving: not the paving, lawn and paths themselves.)
			if y1 > top + 1.5 then
				local name, model = owner(p)
				table.insert(items, { part = p, name = name, model = model, box = box, circle = circle })
			end
		end
	end
end
add(hub)
add(fame)

-- Inside the square.
for _, it in items do
	local b = it.box
	-- (The arches' feet are 2 studs over the edge, as they were before.)
	local edge = HALF + (if it.name == "Arch" then 3 else 0.5)
	if b[1] < -edge or b[2] > edge or b[3] < -edge or b[4] > edge then
		problem(`outside the square: {it.name} {it.part.Name} x {math.floor(b[1])}..{math.floor(b[2])} z {math.floor(b[3])}..{math.floor(b[4])}`)
	end
end

-- Apart: features against each other and against loose props (loose props may stand together:
-- a bench beside its lamp).
local LOOSE_OK = { Hedge = true, Bush = true, Bloom = true, Crown = true, Bulb = true, Drip = true }
local seen = {}
for i, a in items do
	for j = i + 1, #items do
		local b = items[j]
		if a.model ~= b.model and (a.model or b.model) and a.name ~= b.name then
			local A = a.box
			if overlaps(a, b, 0.25) then
				local key = if a.name < b.name then a.name .. " / " .. b.name else b.name .. " / " .. a.name
				if not seen[key] and not LOOSE_OK[a.part.Name] and not LOOSE_OK[b.part.Name] then
					seen[key] = true
					problem(`overlap: {a.name} ({a.part.Name}) and {b.name} ({b.part.Name}) near x {math.floor(A[1])} z {math.floor(A[3])}`)
				end
			end
		end
	end
end

-- The hub's Golden Keys: out of every solid part, and near what the hint says.
local NEAR = { fountain = "Sheet", hedge = "Hedge" }
for _, k in GoldenKeys.LIST do
	if k.area == "Hub" and NEAR[k.id] then
		local at = Vector3.new(k.x, k.y, k.z)
		local best = math.huge
		for _, p in hub:GetDescendants() do
			if p:IsA("BasePart") then
				local l = p.CFrame:PointToObjectSpace(at)
				local s = p.Size / 2
				if p.CanCollide and p.Transparency < 1 and math.abs(l.X) < s.X and math.abs(l.Y) < s.Y and math.abs(l.Z) < s.Z and p.Shape == Enum.PartType.Block then
					problem(`key {k.id} is inside {p.Name}`)
				end
				if p.Name == NEAR[k.id] then
					best = math.min(best, (p.CFrame.Position - at).Magnitude - math.max(s.X, s.Y, s.Z))
				end
			end
		end
		if best > 6 then
			problem(`key {k.id} is {math.floor(best)} studs from the nearest {NEAR[k.id]}`)
		end
	end
end

print(`hubfit: {#items} solid parts on the square ({World.HUB} across)`)
if #problems > 0 then
	for _, s in problems do
		print("  PROBLEM " .. s)
	end
	process.exit(1)
end
print("hubfit: everything fits")
