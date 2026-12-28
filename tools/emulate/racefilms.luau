--!nocheck
-- The Race menu's films (client/RaceFilm), built by the game's own code and written out for
-- tools/emulate/racefilms.mjs to draw:
--   IDS=career,week:beach EVERY=30 lune run tools/emulate/racefilms.luau build/place.rbxl
--   node tools/emulate/racefilms.mjs <web> build/racefilm-<id>.json <out folder>
-- SIZE=340x190 is the card's picture, CENTER=0.6,0.42 where in it the car is held; FROM and TO
-- are frames of the film (60 a second). MINE and RIVAL are car ids. LOW=1 is a phone's lighter set.
local process = require("@lune/process")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local Instance, Color3, CFrame, Vector3 = roblox.Instance, roblox.Color3, roblox.CFrame, roblox.Vector3
pcall(roblox.implementMethod, "Instance", "GetDebugId", function(inst)
	return tostring(inst)
end)
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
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
remotes.Parent = RS
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local SH = RS.Shared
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
local shops = Instance.new("Folder")
shops.Name = "Buildings"
shops.Parent = lib
lib.Parent = RS
local data = emu.require(SH.Game.data)
local RaceFilms = emu.require(SH.RaceFilms)
local Drive = emu.require(SH.CardDrive)
local function colour(id)
	for _, c in data.CARS do
		if c.id == id then
			return c.colors[1]
		end
	end
	return "#e5322d"
end
local function need(id)
	if not shelf:FindFirstChild(id) then
		local m = Builder.build(id, Color3.fromHex(colour(id)))
		m.Name = id
		m.Parent = shelf
	end
end
if process.env.LOW then
	emu.require(client.Detail).low = function()
		return true
	end
end
local RaceFilm = emu.require(client.RaceFilm)
-- Main Street's shops and trees.
local street = { tree = true, palm = true }
for _, q in emu.require(client.DragStrip).streetSlots(100) do
	street[q.def] = true
end
for id in street do
	local m = Builder.build(`{id}@1`)
	if m then
		m.Name = id
		m.Parent = shops
	end
end
local mine = { model = process.env.MINE or "civic", color = process.env.MINECOLOR or "#1e88ff" }
local rival = { model = process.env.RIVAL or "hellcat", color = process.env.RIVALCOLOR or "#e5322d" }
need(mine.model)
need(rival.model)
for _, list in { RaceFilms.WEEK, RaceFilms.WEEK2 } do
	for _, w in list do
		need(w.car)
	end
end
local W, H = string.match(process.env.SIZE or "340x190", "(%d+)x(%d+)")
local cx, cy = string.match(process.env.CENTER or "0.6,0.42", "([%d.]+),([%d.]+)")
local every = tonumber(process.env.EVERY or "30")
local function short(cf)
	local t = { cf:GetComponents() }
	for i, x in t do
		t[i] = math.floor(x * 10000 + 0.5) / 10000
	end
	return t
end
for id, venue in string.gmatch(process.env.IDS or "career", "([%w]+):?([%w]*)") do
	venue = if venue == "" then nil else venue
	for _, r in RaceFilms.get(id).racers do
		if r.car then
			need(r.car)
		end
	end
	local o = { w = tonumber(W), h = tonumber(H), center = { tonumber(cx), tonumber(cy) }, mine = mine, rival = rival, venue = venue, shape = tonumber(process.env.SHAPE or "") }
	local t0 = os.clock()
	local s = RaceFilm.build(id, id, o, function() end)
	if not s then
		print(id, "nothing to draw (its shapes are missing)")
		continue
	end
	local moving = {}
	for _, p in s.parts do
		moving[p] = true
		p:SetAttribute("Moves", true)
	end
	local marks = {}
	for _, q in s.marks do
		q.part:SetAttribute("Moves", true)
		q.part.Transparency = 0
		table.insert(marks, { part = Gui.partOf(q.part), at = q.at })
	end
	for _, q in s.quads do
		q.part:SetAttribute("Moves", true)
	end
	for _, b in s.blobs do
		b:SetAttribute("Moves", true)
	end
	local parts, count = {}, 0
	for _, d in s.world:GetDescendants() do
		if d:IsA("BasePart") and not d:GetAttribute("Moves") then
			table.insert(parts, Gui.partOf(d))
			count += 1
		end
	end
	local car = {}
	for _, p in s.parts do
		local j = Gui.partOf(p)
		j.cf = { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
		table.insert(car, j)
	end
	local lead = s.films[1]
	-- What gets between the camera and the car it follows, or comes right up to the lens.
	local boxes = {}
	for _, d in s.world:GetDescendants() do
		if d:IsA("BasePart") and not d:GetAttribute("Moves") and d.Transparency < 0.6 and d.Size.Magnitude < 200 then
			table.insert(boxes, { d, d.CFrame, d.Size / 2, d.Size.Magnitude / 2 })
		end
	end
	local met, last = {}, nil
	for n = 0, #lead.view - 1, 6 do
		local at = RaceFilm.show(s, n / Drive.FPS, o)
		local c = lead.car[n + 1]
		local body = CFrame.new(c.p.x, c.p.y + 2.5, c.p.z)
		for _, b in boxes do
			local cf, half = b[2], b[3]
			local best, how = 1e9, nil
			for i = 0, 10 do
				local q = at.Position:Lerp(body.Position, i / 11)
				if (cf.Position - q).Magnitude < b[4] + 3 then
					local w = cf:PointToObjectSpace(q)
					local d = Vector3.new(math.max(0, math.abs(w.X) - half.X), math.max(0, math.abs(w.Y) - half.Y), math.max(0, math.abs(w.Z) - half.Z)).Magnitude
					if d < best then
						best, how = d, i
					end
				end
			end
			if best < (if how == 0 then 2.5 else 1.2) and cf.Y + half.Y > 0.6 then
				local key = `{b[1].Name} ({cf.X // 1}, {cf.Y // 1}, {cf.Z // 1}) {if how == 0 then "at the lens" else "in the way"} shot {lead.shot[n + 1]}`
				met[key] = met[key] or { n, n, b[1].Size }
				met[key][2] = n
			end
		end
	end
	for key, q in met do
		print("  ", key, `frames {q[1]}-{q[2]}, size {q[3]}`)
	end
	local frames = {}
	for n = tonumber(process.env.FROM or "0"), math.min(#lead.view - 1, tonumber(process.env.TO or "99999")), every do
		local at, fov = RaceFilm.show(s, n / Drive.FPS, o)
		local cfs, quads, blobs = {}, {}, {}
		for i = 1, #s.parts do
			cfs[i] = short(s.cfs[i])
		end
		for _, q in s.quads do
			if q.tex.Transparency < 0.995 then
				table.insert(quads, { cf = short(q.part.CFrame), size = q.part.Size.X, t = q.tex.Transparency, u = q.tex.OffsetStudsU / q.part.Size.X, v = q.tex.OffsetStudsV / q.part.Size.X })
			end
		end
		for _, b in s.blobs do
			table.insert(blobs, { cf = short(b.CFrame), size = { b.Size.X, b.Size.Z }, t = b:FindFirstChildOfClass("Texture").Transparency })
		end
		local hits = {}
		for k, film in s.films do
			local c = film.car[n + 1]
			hits[k] = { p = { c.p.x, c.p.y, c.p.z }, slip = c.slip, speed = c.speed }
		end
		table.insert(frames, { n = n, cam = short(at), fov = fov, cfs = cfs, quads = if #quads > 0 then quads else nil, blobs = blobs, laid = s.laid, shot = lead.shot[n + 1], cars = hits })
	end
	print(string.format("%s%s: %d still parts, %d rubber, %d moving, %d puffs, %d frames of %d, built in %.1f s here", id, if venue then ":" .. venue else "", count, #marks, #s.parts, #s.puffs, #frames, #lead.view, os.clock() - t0))
	local look = table.clone(s.look)
	local name = `build/racefilm-{id}{if venue then "-" .. venue else ""}.json`
	fs.writeFile(name, serde.encode("json", { w = tonumber(W), h = tonumber(H), marks = if #marks > 0 then marks else nil, parts = parts, car = car, frames = frames, look = look, smoke = s.smoke }))
end
