--!nocheck
-- Films cars' doors swinging open and shut (client/CarDoor), for tools/emulate/film.mjs to draw.
--
--   lune run tools/emulate/cardoor.luau build/place.rbxl build/door.json <car,car>
--   node tools/emulate/film.mjs <folder with three and playwright> build/door.json build/door.mp4 '{"fov":20,"from":[-40,14,24],"at":[0,2,0]}'
--
-- FPS=60, TURN=<degrees> turns the cars, PANELS=1 gives them custom paint, MODS=gtwing,twintips mods, SKIN=hexcore a skin,
-- "all" for every car with a door. FPS=0 only checks, without the film (three cars' film takes 10 GB).
-- PRETEND=1 takes every shape as uploaded. The meshes need the model build. It fails if a car's door
-- doesn't open, or leaves anything behind or hidden once it's shut.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3

local place, out, ids = process.args[1], process.args[2], string.split(process.args[3] or "civic", ",")
local FPS = tonumber(process.env.FPS or "") or 60
local TURN = math.rad(tonumber(process.env.TURN or "") or 0)
local GAP = tonumber(process.env.GAP or "") or 15
-- (Lune only knows a part's LocalTransparencyModifier once it's been set.)
local function dim(d)
	local ok, v = pcall(function()
		return d.LocalTransparencyModifier
	end)
	return if ok then v else 0
end
local emu = Emu.load(place)
local game = emu.game
local Shared = game:GetService("ReplicatedStorage").Shared
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
Emu.fakeMeshPacks(emu)
if process.env.PRETEND then
	-- (A model build that hasn't been published: its shapes are taken as uploaded.)
	for _, m in emu.require(Shared.Models.Meshes).MESHES do
		m.asset = if m.asset == 0 then 1 else m.asset
	end
end
local Builder = emu.require(Shared.Models.Builder)
local Catalog = emu.require(Shared.Models.Catalog)
if ids[1] == "all" then
	ids = {}
	for id in Catalog.DOORS do
		table.insert(ids, id)
	end
	table.sort(ids)
end
Builder.loadMeshes(1)
-- (A door is only uploaded by a publish: until then its shapes come from the model build.)
Builder.previewMeshes = true
local Gui = require("./gui")
local COLOURS = { "#d6283b", "#1e88e5", "#f4b400", "#2e7d32", "#8e24aa", "#37474f" }

local folder = Instance.new("Folder")
folder.Parent = game.Workspace
local cars = {}
for i, id in ids do
	local m = Builder.build(Catalog.DOORS[id].car or id, Color3.fromHex(COLOURS[(i - 1) % #COLOURS + 1]))
	if process.env.PANELS then
		emu.require(Shared.Models.Panels).apply(m, id, { hood = { color = "#111111" }, doors = { color = "#ffffff" }, roof = { color = "#111111" } }, "gloss", Builder.build)
	end
	if process.env.MODS then
		emu.require(Shared.Models.Mods).fit(m, id, string.split(process.env.MODS, ","), Builder.build)
	end
	if process.env.SKIN then
		emu.require(Shared.Models.Skins).apply(m, process.env.SKIN, nil)
	end
	m:ScaleTo(0.8)
	local at = CFrame.new((i - (#ids + 1) / 2) * GAP, 0, 0) * CFrame.Angles(0, TURN, 0)
	m:PivotTo(at)
	m.Parent = folder
	cars[i] = { id = id, model = m, at = at }
end

local Door = emu.require(Client.CarDoor)
Door.ON = true
local frames, parts = {}, {}
local order, index = {}, {}
local function take()
	-- Every part ever seen, each frame: ones hidden or gone are put far away.
	local here = {}
	for _, d in game.Workspace:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and dim(d) < 0.5 then
			if not index[d] then
				table.insert(order, d)
				index[d] = #order
				table.insert(parts, Gui.partOf(d))
			end
			here[index[d]] = { d.CFrame:GetComponents() }
		end
	end
	table.insert(frames, here)
end
for _, c in cars do
	assert(Door.has(c.id), `{c.id} has no door`)
	Builder.loadDoor(c.id)
	assert(Door.ready(c.id), `{c.id}'s door isn't in`)
	-- (Its pieces go up unseen as you come near, and nothing of the car is hidden for them.)
	Door.near(c.model, c.id)
	Door._step(0)
	assert(game.Workspace:FindFirstChild("CarDoor"), `{c.id}'s door isn't ready beforehand`)
	assert(not Door.isOpen(), `{c.id}'s door is open already`)
	for _, d in c.model:GetDescendants() do
		assert(not d:IsA("BasePart") or dim(d) == 0, `{c.id} has a part hidden before its door's opened`)
	end
	Door.open(c.model, c.id)
	assert(Door.isOpen(), `{c.id}'s door didn't open`)
	-- (Nothing from the far side of the car swings with it: a limo's seats once did. A dome is all across it.)
	local side = Catalog.DOORS[c.id].side
	for _, name in if Catalog.DOORS[c.id].lid or Catalog.DOORS[c.id].leaves then {} else { `door:{c.id}`, `door:{c.id}:panels` } do
		for _, p in Catalog.MODELS[name] or {} do
			assert(p[2] * side - p[9] / 2 > 0, `{name} reaches past the middle of the car`)
		end
	end
	-- (Shut, every piece stands where Builder itself puts it on the car: half a turn round, once it's a
	-- real mesh from Roblox's importer. In real Studio, 2026-12-29, the doors came out scattered.)
	-- (Past the moment the whole car still shows, the windows not in place yet.)
	Door._step(0.75)
	local want, real = {}, 0
	for _, name in { `door:{c.id}`, `shell:{c.id}` } do
		local whole = Builder.build(name)
		whole:ScaleTo(0.8)
		whole:PivotTo(c.model:GetPivot())
		for _, p in whole:GetChildren() do
			table.insert(want, p)
		end
	end
	if not process.env.PANELS then
		local pieces = game.Workspace.CarDoor:GetChildren()
		assert(#pieces == #want, `{c.id}: {#pieces} pieces of {#want}`)
		for _, p in pieces do
			local ok = false
			for _, w in want do
				local d = w.CFrame:ToObjectSpace(p.CFrame)
				ok = ok or (d.Position.Magnitude < 0.01 and d.RightVector.X > 0.999 and d.UpVector.Y > 0.999 and (w.Size - p.Size).Magnitude < 0.01)
			end
			real += if p:IsA("MeshPart") then 1 else 0
			assert(ok, `{c.id}: a {p.ClassName} of the door is out of place`)
		end
		print(c.id, #pieces, "pieces in place,", real, "real meshes")
	end
	for f = 1, 60 * 2 do
		if f == 70 then
			Door.shut(0)
		end
		Door._step(1 / 60)
		if FPS > 0 and f % (60 / FPS) == 0 then
			take()
		end
	end
	assert(not Door.isOpen(), `{c.id}'s door didn't shut`)
	assert(game.Workspace:FindFirstChild("CarDoor") == nil, "the door was left behind")
	for _, d in c.model:GetDescendants() do
		assert(not d:IsA("BasePart") or dim(d) == 0, `{c.id} was left with a part hidden`)
	end
end
local rows = {}
for f, here in frames do
	local row = {}
	for i = 1, #order do
		local c = here[i] or { 0, -900, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
		for j = 1, 12 do
			row[(i - 1) * 12 + j] = math.round(c[j] * 10000) / 10000
		end
	end
	rows[f] = row
end
fs.writeFile(out, serde.encode("json", { fps = FPS, parts = parts, frames = rows, width = 60 }))
print(`filmed {#cars} cars' doors, {#order} parts, {#rows} frames`)
