--!nocheck
-- The Citywide Mystery's places in 3D (shared/CaseBoard in Velora Square, shared/LostCarriage
-- behind Wildflower Farm, Detective Quill), one scene file per view, for render.mjs:
--   lune run tools/emulate/linezero3d.luau build/place.rbxl [season]
--   node tools/emulate/render.mjs /tmp/web build/linezero3d-<view>.json out.png
-- VIEWS=board,inside picks some.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
require("./faces")(emu)
local season = process.args[2] or "winter"
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
-- (What the client's own modules wait for before they start.)
if not RS:FindFirstChild("Cartopia") then
	local remotes = Instance.new("Folder")
	remotes.Name = "Cartopia"
	for class, names in { RemoteFunction = { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink" }, RemoteEvent = { "Town", "Kart", "LevelPicture" } } do
		for _, n in names do
			local r = Instance.new(class)
			r.Name = n
			r.Parent = remotes
		end
	end
	remotes.Parent = RS
end
local SH = RS.Shared
pcall(function()
	emu.require(client.AvatarMeshes).preview = true
end)
-- The hens' meshes (build/meshes.json must have the animals': tools/models/build.mjs).
Emu.fakeMeshPacks(emu)
local Builder = emu.require(SH.Models.Builder)
pcall(Builder.loadMeshes, 1)
pcall(Builder.loadLate)
Emu.resumeWaits(3)
local Farmland = emu.require(client.Farmland)
local Metro = emu.require(SH.Metro)
local Landscape = emu.require(SH.Landscape)
local FarmProps = emu.require(SH.FarmProps)
local LostCarriage = emu.require(SH.LostCarriage)
local LineZero = emu.require(SH.LineZero)

local function build(pieces, frame, keep)
	local out = {}
	for _, p in pieces do
		if p.lod ~= "mid" and not p.who and (not keep or keep(p)) then
			local ok, part = pcall(Farmland.makePart, p, frame)
			if ok and part and (part.Transparency < 1 or p.text) then
				table.insert(out, Gui.partOf(part))
			elseif not ok then
				print(p.n, part)
			end
		end
	end
	return out
end
local function slab(x, y, z, w, d, c)
	local g = Instance.new("Part")
	g.Size = Vector3.new(w, 1, d)
	g.CFrame = CFrame.new(x, y - 0.5, z)
	g.Color = roblox.Color3.fromHex(c)
	return Gui.partOf(g)
end
local function add(into, list)
	for _, p in list do
		table.insert(into, p)
	end
end

local P = LineZero.places()
local grass = if season == "winter" then "#eef2f5" else "#7fae52"
-- Velora Square, the block's own pieces near the board; Nora.
local square = {}
for _, s in Metro.spots(season, true) do
	if (s.x - P.board.x) ^ 2 + (s.z - P.board.z) ^ 2 < 190 ^ 2 and s.tall == 0 then
		local frame = CFrame.new(s.x, s.y - FarmProps.SINK, s.z) * CFrame.Angles(0, s.yaw, 0)
		add(square, build(s.make(), frame, function(p)
			local at = frame * Vector3.new(p.u, p.y, p.v)
			return (at.X - P.board.x) ^ 2 + (at.Z - P.board.z) ^ 2 < 90 ^ 2 or p.w > 100
		end))
	end
end
local QuestFolk = emu.require(client.QuestFolk)
do
	local m = Instance.new("Model")
	local look = emu.require(SH.SideQuests).LOOKS.noraquill
	local n = P.nora
	local f = QuestFolk.build("case:nora", look, CFrame.new(n.x, n.y, n.z) * CFrame.Angles(0, n.yaw + math.pi, 0), m)
	QuestFolk.setHold(f, look.hold)
	QuestFolk.update(f, 0, nil)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(square, Gui.partOf(d))
		end
	end
end
-- What client/LineZero draws on the cork and a station's map (linezerocards' boardart and mapart6
-- pictures: pass them in the scene's `textures` as "board" and "map", data: URLs).
local function picture(at, w, h, d, image, into)
	local g = Instance.new("Part")
	g.Size = Vector3.new(w, h, d)
	g.CFrame = at
	g.Transparency = 1
	local p = Gui.partOf(g)
	p.picture = { image = image, face = "Front" }
	table.insert(into or square, p)
end
do
	local B = emu.require(SH.CaseBoard).FACE
	local function at(o)
		return CFrame.new(o.x, o.y, o.z) * CFrame.Angles(0, o.yaw, 0)
	end
	picture(at(P.board) * CFrame.new(0, B.y, B.b - 0.02), B.w, B.h, 0.04, "board")
	picture(at(P.maps[6]), 4.4, 3.4, 0.26, "map")
end
-- The carriage, the farm behind it.
local S = LostCarriage.SITE
local frame = CFrame.new(S.x, S.y, S.z) * CFrame.Angles(0, S.yaw, 0)
local field = { slab(S.x, S.y - 0.35, S.z, 700, 700, grass) }
add(field, build(LostCarriage.pieces(season, function(u, v)
	local p = frame * Vector3.new(u, 0, v)
	return Landscape.sample(p.X, p.Z).h - S.y
end), frame))
-- (This player's own tags, cards and hatch; STATE=before or open for the other two ways it's seen.)
local state = process.env.STATE
add(field, build(emu.require(client.LineZero).carriage({ solved = { true, state == "open", false, false }, luggage = if state == "before" then nil else LineZero.luggage(4242) }), frame))
local farm = Landscape.FARMS[S.farm]
add(field, build(FarmProps.pieces(farm.kind, farm.seed, season), CFrame.fromMatrix(Vector3.new(farm.x, farm.y - FarmProps.SINK, farm.z), Vector3.new(farm.ax, 0, farm.az), Vector3.yAxis)))

-- The signal box beside the highway, on its own ground, with the roadside's (STATE=open: power on).
local SignalBox, MetroEdge = emu.require(SH.SignalBox), emu.require(SH.MetroEdge)
local G = SignalBox.site()
local gframe = CFrame.new(G.x, G.y, G.z) * CFrame.Angles(0, G.yaw, 0)
local verge = {}
add(verge, build(SignalBox.pieces(season, function(u, v)
	local p = gframe * Vector3.new(u, 0, v)
	return MetroEdge.sample(p.X, p.Z).h - G.y
end), gframe))
add(verge, build(emu.require(client.LineZero).signal({ solved = { true, true, true, state == "open" }, boards = if state == "open" then 3 else 1 }), gframe))
do
	local B = SignalBox.BOARD
	picture(gframe * CFrame.new(B.u, B.y, B.v - 0.05), B.w, B.h, 0.04, if state == "open" then "power" else "track", verge)
end
for _, q in MetroEdge.ground(season, "meadow") do
	if (q.x - G.x) ^ 2 + (q.z - G.z) ^ 2 < 320 ^ 2 then
		local p = table.clone(q)
		p.u, p.v = q.x, q.z
		local ok, part = pcall(Farmland.makePart, p, CFrame.new())
		if ok and part and part.Transparency < 1 then
			table.insert(verge, Gui.partOf(part))
		end
	end
end

local function from(spot, x, y, z)
	local p = CFrame.new(spot.x, spot.y, spot.z) * CFrame.Angles(0, spot.yaw, 0) * Vector3.new(x, y, z)
	return { p.X, p.Y, p.Z }
end
local b, c = P.board, P.carriage
local VIEWS = {
	board = { square, from(b, 6, 7, -24), from(b, 1, 5.5, 0), 50 },
	boardback = { square, from(b, -8, 7, 20), from(b, 0, 5.5, 0), 50 },
	steps = { square, from(b, 0, 7, -44), from(b, 0, 5, 0), 55 },
	map = { square, from(P.maps[6], 0, 0.5, -7), from(P.maps[6], 0, 0, 0), 60 },
	carriage = { field, from(c, 30, 12, -38), from(c, 2, 5, 0), 55 },
	photo = { field, from(c, -30, 9, 40), from(c, -3, 6, 0), 60 },
	inside = { field, from(c, -19, 9.6, 0), from(c, 6, 6.4, 0.4), 75 },
	insideback = { field, from(c, 12, 9.6, 0), from(c, -12, 6, 0.4), 75 },
	hatch = { field, from(c, 10, 10.5, 2), from(c, 17.6, 4, 0), 60 },
	seats = { field, from(c, -4, 9, -5), from(c, -4, 8.6, 6), 80 },
	signal = { verge, from(G, 20, 11, -42), from(G, 0, 8, 0), 55 },
	signalfar = { verge, from(G, 30, 12, -90), from(G, 0, 8, 0), 55 },
	signalend = { verge, from(G, 34, 12, -14), from(G, 4, 7, 0), 55 },
	signalback = { verge, from(G, -26, 12, 28), from(G, 0, 8, 0), 55 },
	signalin = { verge, from(G, 8.6, 14, -2), from(G, -4, 11.5, 3), 80 },
	signallevers = { verge, from(G, -1, 13.6, -4), from(G, -1, 12, 5), 75 },
	signaldesk = { verge, from(G, 6, 14.5, 3), from(G, -9, 11, -1.5), 75 },
	cab = { field, from(c, 44, 8, -14), from(c, 20, 6, 0), 55 },
}
for name, v in VIEWS do
	if not process.env.VIEWS or table.find(string.split(process.env.VIEWS, ","), name) then
		-- (Drawn round the origin, where the renderer's sun and fog are.)
		local o = v[3]
		local parts = {}
		for i, p in v[1] do
			local cf = table.clone(p.cf)
			for k = 1, 3 do
				cf[k] -= o[k]
			end
			parts[i] = table.clone(p)
			parts[i].cf = cf
		end
		v[2] = { v[2][1] - o[1], v[2][2] - o[2], v[2][3] - o[3] }
		v[3] = { 0, 0, 0 }
		fs.writeFile(`build/linezero3d-{name}.json`, serde.encode("json", { parts = parts, camera = { from = v[2], at = v[3], fov = v[4], near = 0.3 } }))
	end
end
print("ok", #square, #field)
