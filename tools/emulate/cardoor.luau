--!nocheck
-- Films cars' doors swinging open and shut (client/CarDoor), for tools/emulate/film.mjs to draw.
--
--   lune run tools/emulate/cardoor.luau build/place.rbxl build/door.json <car,car>
--   node tools/emulate/film.mjs <folder with three and playwright> build/door.json build/door.mp4 '{"fov":20,"from":[-40,14,24],"at":[0,2,0]}'
--
-- FPS=60, TURN=<degrees> turns the cars, PANELS=1 gives them custom paint, MODS=gtwing,twintips mods. The meshes need the model build. It fails if a car's door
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
local Builder = emu.require(Shared.Models.Builder)
Builder.loadMeshes(1)
-- (A door is only uploaded by a publish: until then its shapes come from the model build.)
Builder.previewMeshes = true
local Gui = require("./gui")
local COLOURS = { "#d6283b", "#1e88e5", "#f4b400", "#2e7d32", "#8e24aa", "#37474f" }

local folder = Instance.new("Folder")
folder.Parent = game.Workspace
local cars = {}
for i, id in ids do
	local m = Builder.build(id, Color3.fromHex(COLOURS[(i - 1) % #COLOURS + 1]))
	if process.env.PANELS then
		emu.require(Shared.Models.Panels).apply(m, id, { hood = { color = "#111111" }, doors = { color = "#ffffff" }, roof = { color = "#111111" } }, "gloss", Builder.build)
	end
	if process.env.MODS then
		emu.require(Shared.Models.Mods).fit(m, id, string.split(process.env.MODS, ","), Builder.build)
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
	assert(Door.ready(c.id), `{c.id}'s door isn't in`)
	Door.open(c.model, c.id)
	assert(Door.isOpen(), `{c.id}'s door didn't open`)
	for f = 1, 60 * 1.6 do
		if f == 45 then
			Door.shut(0)
		end
		Door._step(1 / 60)
		if f % (60 / FPS) == 0 then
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
