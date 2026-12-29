--!nocheck
-- The films of the secrets' prize cards, frame by frame (see below).
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2, Color3 = roblox.Instance, roblox.Vector2, roblox.UDim2, roblox.Color3

local fs = require("@lune/fs") local serde = require("@lune/serde")
local signals = {}
local function signalFor(inst, name)
	local key = tostring(inst:GetDebugId()) .. name
	local s = signals[key]
	if s then
		return s
	end
	local fns = {}
	s = { fns = fns }
	function s:Connect(fn)
		local c = { Connected = true }
		fns[c] = fn
		function c:Disconnect()
			fns[c] = nil
		end
		return c
	end
	function s:Once(fn)
		return s:Connect(fn)
	end
	function s:Wait() end
	function s:Fire(...)
		for _, fn in table.clone(fns) do
			fn(...)
		end
	end
	signals[key] = s
	return s
end
for _, pair in { { "GuiButton", "Activated" }, { "GuiButton", "MouseButton1Down" }, { "GuiButton", "MouseButton1Up" }, { "GuiObject", "MouseEnter" }, { "GuiObject", "MouseLeave" } } do
	pcall(roblox.implementProperty, pair[1], pair[2], function(inst)
		return signalFor(inst, pair[2])
	end)
end
pcall(roblox.implementMethod, "Instance", "GetDebugId", function(inst)
	local id = inst:GetAttribute("__dbg")
	if not id then
		id = tostring(math.random(1, 1e9))
		inst:SetAttribute("__dbg", id)
	end
	return id
end)

local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
-- For render.mjs:
--   lune run tools/emulate/secretprize.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/secretprize.json build/secretprize-<id>-<size>.png build/secretprize-<id>-<size>-gui.json
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local store = emu.require(game:GetService("ReplicatedStorage").Shared.Game.store)
local SecretPrize = emu.require(client.Popups.SecretPrize)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")

-- The prize cards' films (shared/CardFilms), for tools/emulate/cardfilm.mjs:
--   IDS=station13 lune run tools/emulate/cardfilm.luau build/place.rbxl
--   node tools/emulate/cardfilm.mjs <web> build/cardfilm-<id>.json <out folder> [every]
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local SH = game:GetService("ReplicatedStorage").Shared
local RS = game:GetService("ReplicatedStorage")
Emu.fakeMeshPacks(emu)
local Builder = emu.require(SH.Models.Builder)
pcall(Builder.loadMeshes, 1)
pcall(Builder.useLibrary, 1)
Builder.previewMeshes = true
local lib = Instance.new("Folder")
lib.Name = "ModelLibrary"
lib:SetAttribute("Ready", true)
local shelf = Instance.new("Folder")
shelf.Name = "Cars"
shelf.Parent = lib
lib.Parent = RS
local Farmland = emu.require(client.Farmland)
local Thumb = emu.require(client.Thumb)
local Wheels = emu.require(SH.Models.Wheels)
local Drive = emu.require(SH.CardDrive)
local Films = emu.require(SH.CardFilms)
local CardFilm = emu.require(client.CardFilm)
local data = emu.require(SH.Game.data)
for id in string.gmatch(process.env.IDS or "station13", "[^,]+") do
	local f = Films.get(id)
	local def
	for _, c in data.CARS do
		if c.id == f.car then
			def = c
		end
	end
	local m0 = Builder.build(f.car, Color3.fromHex(def.colors[1]))
	m0.Name = f.car
	m0.Parent = shelf
	local model = Thumb.carModel(f.car, { color = def.colors[1] })
	local rig = CardFilm.rig(model, f.car)
	local film = Drive.film(rig.car, Films.legs(f))
	local parts, lights = {}, {}
	local t0 = os.clock()
	local sections, cars = f.set()
	local t1 = os.clock()
	if process.env.SEEN ~= "0" then
		sections, cars = Films.seen(film, sections, cars, 744 / 270, tonumber(process.env.SMALL) or 0.004)
	end
	print(string.format("set %.0f ms, seen %.0f ms", (t1 - t0) * 1000, (os.clock() - t1) * 1000))
	for _, c in cars or {} do
		local m = Builder.build(c.model, c.color and Color3.fromHex(c.color) or nil)
		if m and #m:GetChildren() > 0 then
			m:PivotTo(CFrame.new(c.x, c.y, c.z) * CFrame.Angles(0, c.yaw, 0))
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(parts, Gui.partOf(d))
				end
			end
		else
			print("no model", c.model)
		end
	end
	for _, q in sections do
		local frame = CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, q.yaw, 0) * CFrame.Angles(0, 0, q.tilt)
		for _, p in q.pieces do
			if p.s == "Model" then
				local tree = CardFilm.prop(p, frame)
				if not tree then
					print("no model", p.model or p.tree)
				else
					for _, d in tree:GetDescendants() do
						if d:IsA("BasePart") then
							table.insert(parts, Gui.partOf(d))
						end
					end
				end
				continue
			end
			local ok, part = pcall(Farmland.makePart, p, frame)
			if ok and part then
				if part:IsA("Model") then
					for _, d in part:GetDescendants() do
						if d:IsA("BasePart") then
							table.insert(parts, Gui.partOf(d))
						end
					end
				else
					table.insert(parts, Gui.partOf(part))
				end
				if p.light then
					local a = frame:PointToWorldSpace(Vector3.new(p.u, p.y, p.v))
					table.insert(lights, { a.X, a.Y, a.Z, p.light.colour, p.light.range, p.light.brightness })
				end
			else
				print("bad piece", p.n, part)
			end
		end
	end
	local groups = {}
	for i, part in rig.parts do
		local j = Gui.partOf(part)
		j.cf = { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
		table.insert(groups, j)
	end
	local frames = {}
	for i, v in film.view do
		local c = film.car[i]
		local cfs = CardFilm.pose(rig, film, i, i, 0)
		local list = {}
		for k, cf in cfs do
			local t = { cf:GetComponents() }
			for a, x in t do
				t[a] = math.floor(x * 10000 + 0.5) / 10000
			end
			list[k] = t
		end
		frames[i] = { cam = { v.p.x, v.p.y, v.p.z }, aim = { v.a.x, v.a.y, v.a.z }, fov = v.fov, tilt = v.tilt, cfs = list, p = { c.p.x, c.p.y, c.p.z }, x = { c.x.x, c.x.y, c.x.z }, y = { c.y.x, c.y.y, c.y.z }, z = { c.z.x, c.z.y, c.z.z }, v = { c.v.x, c.v.y, c.v.z }, slip = c.slip, air = c.air, hit = c.hit, speed = c.speed, rate = c.rate, push = c.push, shot = film.shot[i] }
	end
	print(id, #parts, "parts", #lights, "lights", #groups, "car parts", #frames, "frames")
	fs.writeFile(`build/cardfilm-{id}.json`, serde.encode("json", { parts = parts, lamps = lights, car = groups, frames = frames, look = f.look, beam = f.beam, key = f.key, sparks = f.sparks, smoke = f.smoke, spray = f.spray, trail = f.trail, wheels = rig.spots }))
end
