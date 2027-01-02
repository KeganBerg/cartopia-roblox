--!nocheck
-- The pack opening (client/Popups/PackOpen), frame by frame.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2, Color3 = roblox.Instance, roblox.Vector2, roblox.UDim2, roblox.Color3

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
-- The pack opening (client/Popups/PackOpen) drawn at chosen moments of its timeline (TIMES, seconds;
-- default a strip through every beat), for a car pack, a gem pack and three packs at once, on a
-- laptop, a phone sideways and a phone upright. For render.mjs:
--   CASES=car SIZE=laptop TIMES=0.2,0.8,1.25 lune run tools/emulate/packopen.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/packopen.json out.png build/packopen-<case>-<size>-<t>-gui.json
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
local PackOpen = emu.require(client.Popups.PackOpen)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local CASES = {
	car = { pack = "car-scatto", cars = { "scatto" }, gems = 400 },
	gems = { pack = "bag", gems = 6500, coins = 5000, parts = 40 },
	three = { pack = "car-scatto", cars = { "scatto" }, gems = 2000, coins = 5000, parts = 40 },
}
-- Prize cards (the Lucky Roll's orb, the Crate Depot's ten): a plain block stands in for each prize's
-- picture (previews draw no ViewportFrames).
local function item(name, rank, hex, chips)
	return {
		name = name,
		rank = rank,
		color = Color3.fromHex(hex),
		chips = chips,
		art = function(box, w, h)
			Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(math.min(w, h) * 0.8, math.min(w, h) * 0.8), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.6, ZIndex = box.ZIndex, Parent = box }, { Ui.corner(18) })
		end,
	}
end
CASES.roll = { head = "New best roll!", opener = "orb", button = "Keep rolling", burst = { rank = "legendary", color = Color3.fromHex("#ffb21f") }, items = { item("Gold Liberty Brawler", "epic", "#ffc94d", { "1 in 25K", "NEW CAR!" }) } }
local ten = {}
for i, r in { { "Traffic Cone", "common", "#9aa7b3" }, { "Chrome Rims", "rare", "#3d9cff" }, { "Sky Paint", "common", "#9aa7b3" }, { "Neon Underglow Kit", "epic", "#a64dff" }, { "Ducktail Spoiler", "rare", "#3d9cff" }, { "Air Horn", "common", "#9aa7b3" }, { "Flame Decal", "rare", "#3d9cff" }, { "Party Hat", "epic", "#a64dff" }, { "40 Gems", "common", "#9aa7b3" }, { "Orafo V12", "legendary", "#ffb21f" } } do
	ten[i] = item(r[1], r[2], r[3], if r[2] == "legendary" then { "NEW CAR!" } else nil)
end
CASES.ten = { head = "10 crates opened!", opener = "none", items = ten, burst = { rank = "epic", color = Color3.fromHex("#c07bff") }, again = { label = "Open 10 more", onClick = function() end } }
CASES.longname = { head = "New best roll!", opener = "orb", button = "Keep rolling", burst = { rank = "divine", color = Color3.fromHex("#ff4dff"), rainbow = true }, items = { item("Diamond Lakeside Lowrider", "divine", "#4dd9ff", { "1 in 960Qa", "NEW CAR!" }) } }
CASES.one = { head = "Crate opened!", opener = "none", items = { ten[4] }, burst = { rank = "epic", color = Color3.fromHex("#c07bff") }, again = { label = "Open again", onClick = function() end } }
-- The Lucky Roll's celebration, level1 to level8 (client/Popups/RollShow). TIMES count from its burst
-- when they start with b: TIMES=b-0.6,b0.1,b2. ROLL_CAR=seraph: that car, at its own odds on level8.
local RollTex = emu.require(game:GetService("ReplicatedStorage").Shared.AuraTextures)
local RollShow = emu.require(client.Popups.RollShow)
local RollWorld = emu.require(client.RollWorld)
for _, t in RollTex do
	if t.id == 0 then
		t.id = 1 -- (not uploaded yet: counts as there)
	end
end
RollShow.preview = true
local Data = emu.require(game:GetService("ReplicatedStorage").Shared.Game.data)
local Thumb = emu.require(client.Thumb)
-- (The real cars, where build/meshes.json has their meshes: as in secretprize.luau.)
Emu.fakeMeshPacks(emu)
local Builder = emu.require(game:GetService("ReplicatedStorage").Shared.Models.Builder)
pcall(Builder.loadMeshes, 1)
pcall(Builder.useLibrary, 1)
Builder.previewMeshes = true
local lib = Instance.new("Folder")
lib.Name = "ModelLibrary"
lib:SetAttribute("Ready", true)
local shelf = Instance.new("Folder")
shelf.Name = "Cars"
shelf.Parent = lib
lib.Parent = game:GetService("ReplicatedStorage")
for i, l in { { 70, "uncommon", "#3cc85a", "lowrider" }, { 250, "rare", "#2f8bff", "kitsune" }, { 2500, "epic", "#a64dff", "gullwing" }, { 25000, "legendary", "#ffb300", "rattler" }, { 380000, "mythic", "#ff3d7f", "hover" }, { 2.5e6, "celestial", "#7df9ff", "wraith" }, { 25e6, "divine", "#ffffff", "eclat" }, { 1.2e9, "divine", "#d7a6ff", "paradox" } } do
	if process.env.ROLL_CAR then
		l[4] = process.env.ROLL_CAR
		l[1] = if i < 8 then l[1] else emu.require(game:GetService("ReplicatedStorage").Shared.RollOdds).tierOf(l[4]).x
	end
	local c = Color3.fromHex(l[3])
	assert(RollShow.level(l[1]) == i)
	if not string.find("," .. (process.env.CASES or "level1") .. ",", ",level" .. i .. ",", 1, true) then
		continue
	end
	local def = Data.carDef(l[4])
	local built = string.find("," .. (process.env.CASES or "") .. ",", ",level" .. i .. ",", 1, true) and Builder.build(l[4], Color3.fromHex(def.colors[1]))
	if built then
		built.Name = l[4]
		built.Parent = shelf
	end
	local it = item(def.name, l[2], l[3], { "1 in " .. emu.require(game:GetService("ReplicatedStorage").Shared.RollOdds).short(l[1]), "NEW CAR!" })
	-- (The real car where this build has its model: see tools/models/build.mjs, RBX_ONLY=cars.)
	local plain = it.art
	it.art = function(box, w, h)
		local ok, vp = pcall(Thumb.car, l[4], UDim2.fromScale(1, 1), { color = def.colors[1], finish = "gloss" })
		if ok and vp then
			vp.BackgroundTransparency = 1
			vp.ZIndex = box.ZIndex
			vp.Parent = box
		else
			plain(box, w, h)
		end
	end
	local lead = { id = l[4], color = def.colors[1], finish = "gloss" }
	CASES["level" .. i] = { head = RollShow.head(i), opener = "orb", button = "Keep rolling", charge = RollShow.charge(i, lead), scene = RollShow.scene(i, l[1], c, nil, lead), burst = { rank = RollShow.rank(i), color = c, rainbow = i >= 7 }, items = { it } }
end
local world3d: any = nil
local function worldOf(folder)
	local list, pics, parts, at = {}, {}, {}, {}
	local function key(cf)
		return table.concat({ cf:GetComponents() }, " ")
	end
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			local gui = d:FindFirstChildOfClass("BillboardGui") or d:FindFirstChildOfClass("SurfaceGui")
			local img = gui and gui:FindFirstChildOfClass("ImageLabel")
			if img then
				table.insert(pics, { part = d, img = img, board = gui:IsA("BillboardGui"), key = string.sub(img.Name, 6), w = if gui:IsA("BillboardGui") then gui.Size.X.Scale else d.Size.X, h = if gui:IsA("BillboardGui") then gui.Size.Y.Scale else d.Size.Z })
			else
				table.insert(list, d)
				table.insert(parts, Gui.partOf(d))
				table.insert(at, key(d.CFrame))
			end
		end
	end
	local look = RollShow.look
	local out = { parts = parts, frames = {}, look = { ambient = look.ambient:ToHex(), brightness = look.brightness, exposure = look.exposure, bloom = look.bloom, saturation = look.saturation, contrast = look.contrast, fog = look.fog:ToHex(), fogStart = look.fogStart, fogEnd = look.fogEnd }, pics = {} }
	for i, q in pics do
		out.pics[i] = { board = q.board, key = q.key, w = q.w, h = q.h }
	end
	print(`the place: {#parts} parts, {#pics} pictures`)
	local color = {}
	for i, p in parts do
		color[i] = p.color
	end
	local clear = {}
	return {
		data = out,
		moment = function(name, world)
			local eye, fov = world.view()
			local moved, tints, fades, soft = {}, {}, {}, {}
			for i, d in list do
				local k = key(d.CFrame)
				if k ~= at[i] then
					at[i] = k
					table.insert(moved, { i - 1, d.CFrame:GetComponents() })
				end
				local c = d.Color:ToHex()
				if c ~= color[i] then
					color[i] = c
					table.insert(tints, { i - 1, c })
				end
				local t = d.Transparency
				if t ~= (clear[i] or parts[i].transparency) then
					clear[i] = t
					table.insert(fades, { i - 1, t })
				end
			end
			for i, q in pics do
				soft[i] = { math.round(q.img.ImageTransparency * 1000) / 1000, q.img.ImageColor3:ToHex(), q.part.CFrame:GetComponents() }
			end
			table.insert(out.frames, { name = name, cam = { eye:GetComponents() }, fov = fov, moved = moved, tints = tints, fades = fades, soft = soft })
		end,
	}
end
local TIMES = {}
for t in string.gmatch(process.env.TIMES or "0.15,0.4,0.8,1.15,1.26,1.4,1.6,1.8,1.86,2.0,2.2,2.6,3.2,4.0", "[^,]+") do
	table.insert(TIMES, t)
end
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
for case, o in CASES do
	if process.env.CASES and not string.find(process.env.CASES, case, 1, true) then
		continue
	end
	for size, wh in SIZES do
		if process.env.SIZE and process.env.SIZE ~= size then
			continue
		end
		local W, H = wh[1], wh[2]
		local cam = Instance.new("Camera")
		cam.ViewportSize = Vector2.new(W, H)
		game.Workspace.CurrentCamera = cam
		local gui = Instance.new("ScreenGui")
		gui.Name = "PackOpen"
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		Ui.new("Frame", { Name = "Town", Visible = o.scene == nil, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#2a2420"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		local opts = table.clone(o)
		opts.head = opts.head or "Purchase successful!"
		PackOpen.show({ gui = root, open = function() end, toast = function() end }, opts, function() end)
		Emu.resumeWaits()
		-- LIVE=1: the whole show played through at 30 frames a second, sounds, paper and all.
		if process.env.LIVE then
			local most, sum, count, spent = 0, 0, 0, 0
			RollWorld.sharing = true
			for f = 0, 30 * 20 do
				local from = os.clock()
				PackOpen.debugSet(f / 30, true)
				spent += os.clock() - from
				if RollShow.world then
					local n = RollShow.world.moved()
					most, sum, count = math.max(most, n), sum + n, count + 1
				end
			end
			RollWorld.sharing = false
			-- (What a moment costs: parts moved, and time next to another place's.)
			print(`moved each frame: {math.floor(sum / math.max(1, count))} parts, at most {most}; {math.floor(spent / 601 * 100000) / 100} ms`)
			print(`played {case} {size}`)
		end
		for _, name in TIMES do
			local fromBurst = string.match(name, "^b(.+)$")
			local t = if fromBurst then PackOpen.T.shake + (o.charge or 0.78) + tonumber(fromBurst) else tonumber(name)
			PackOpen.debugSet(t, false)
			-- The soft pictures (build/auratex, from tools/auratex/build.mjs) by name.
			for _, d in gui:GetDescendants() do
				if d:IsA("ImageLabel") then
					local key = string.gsub(d.Name, "^Show_", "")
					if RollTex[string.lower(key)] then
						d:SetAttribute("Key", "auratex:" .. string.lower(key))
					end
				end
			end
			-- The place behind it (client/RollWorld), for tools/emulate/rollfilm.mjs: everything in it
			-- once, then what moved, the camera and the soft pictures for each moment.
			local world = RollShow.world
			if o.scene and world then
				world3d = world3d or worldOf(world.folder)
				world3d.moment(name, world)
			end
			local nodes = Gui.dump(gui, W, H)
			fs.writeFile(`build/packopen-{case}-{size}-{name}-gui.json`, serde.encode("json", { nodes = nodes, bubbles = {} }))
		end
		if world3d then
			fs.writeFile(`build/rollworld-{case}-{size}.json`, serde.encode("json", world3d.data))
			world3d = nil
		end
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/packopen.json", serde.encode("json", { parts = {} }))
print("ok")
