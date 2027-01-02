--!nocheck
-- Buildings landing and growing in a player's town (client/BuildLand), drawn by the game's own TownView: checks,
-- and with an output file, a film for tools/emulate/film.mjs.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/landing.luau build/place.rbxl [out.json]

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local Gui = require("./gui")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3
local Enum = roblox.Enum
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local out = process.args[2]
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local FPS = 60

-- Stand-ins: the dust in the air, and the sound.
local now, air, emitted = 0, {}, 0
local rng = 7
local function rnd(a, b)
	rng = rng * 16807 % 2147483647
	return a + (b - a) * rng / 2147483647
end
local function along(seq, u)
	local k = seq.Keypoints
	for i = 1, #k - 1 do
		if u <= k[i + 1].Time then
			return k[i].Value + (k[i + 1].Value - k[i].Value) * (u - k[i].Time) / (k[i + 1].Time - k[i].Time)
		end
	end
	return k[#k].Value
end
roblox.implementMethod("ParticleEmitter", "Emit", function(e, n)
	emitted += n
	for _ = 1, n do
		local cf, sz = e.Parent.CFrame, e.Parent.Size
		local a, b = math.rad(rnd(-e.SpreadAngle.X, e.SpreadAngle.X)), math.rad(rnd(-e.SpreadAngle.Y, e.SpreadAngle.Y))
		table.insert(air, {
			at = (cf * CFrame.new(rnd(-sz.X, sz.X) / 2, rnd(-sz.Y, sz.Y) / 2, rnd(-sz.Z, sz.Z) / 2)).Position,
			v = (if e.EmissionDirection == Enum.NormalId.Top then (cf * CFrame.Angles(a, 0, b)).UpVector else (cf * CFrame.Angles(0, a, 0) * CFrame.Angles(b, 0, 0)).LookVector) * rnd(e.Speed.Min, e.Speed.Max),
			born = now, life = rnd(e.Lifetime.Min, e.Lifetime.Max), turn = rnd(0, 6.28), size = e.Size, clear = e.Transparency, drag = e.Drag, up = e.Acceleration,
			colour = "#" .. e.Color.Keypoints[1].Value:ToHex(),
		})
	end
end)
emu.require(Client.Sounds.Mixer).sound = function()
	return nil
end

local store = emu.require(RS.Shared.Game.store)
emu.require(RS.Shared.Game.__js).setClock(function()
	return 1760000000000
end)
local SSS = game:GetService("ServerScriptService").Server
local towns = emu.require(SSS.Towns).new(store, function()
	return 1760000000000
end)
towns:open(1, nil)
local folder = Instance.new("Folder")
folder.Name = "Towns"
folder.Parent = game.Workspace
Emu.fakeMeshPacks(emu)
emu.require(RS.Shared.Models.Builder).loadMeshes(1)
local view = emu.require(SSS.TownView).new(folder, "Player1", Vector3.zero, 1, function() end)
local BuildLand = emu.require(Client.BuildLand)
local buildings = view.folder.Buildings

local TownDetail = emu.require(Client.TownDetail)
-- (Its list as text, the same however Lune orders it; to a hundredth of a stud.)
local function planOf(m)
	local lines = {}
	for i, p in TownDetail.plan(m) do
		lines[i] = string.format("%s %.2f %.2f %.2f %.2f %.2f %.2f %s", tostring(p.s), p.x or 0, p.y or 0, p.z or 0, p.w or 0, p.h or 0, p.d or 0, tostring(p.c))
	end
	return table.concat(lines, "\n")
end
local function dressing(m)
	local dress, chimney = Instance.new("Model"), Instance.new("Part")
	chimney.Name, chimney.Size, chimney.CFrame = "Chimney", Vector3.new(1, 3, 1), CFrame.new(m.Hit.CFrame.Position.X, 20, m.Hit.CFrame.Position.Z)
	chimney.Parent = dress
	return dress
end

local function at(uid, def, x, z, level, merge)
	return { uid = uid, def = def, x = x, z = z, level = level, merge = merge }
end
local seen = {}
-- The town as `list` has it, its new models arriving as they do in the game.
local function town(list)
	towns:_with(1, function()
		store.useGame.setState({ level = 60, buildings = list })
	end)
	local save = towns:snapshot(1).save
	view:render(save)
	for _, have in view.buildings do
		if not seen[have] then
			seen[have] = true
			BuildLand.arrive(have.model)
		end
	end
end
local function partsOf()
	local list = {}
	for _, d in buildings:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Hit" and d.Transparency < 1 then
			table.insert(list, d)
		end
	end
	return list
end

local function around(list)
	return { at("a", "house", 5, 5, 4), at("t", "tree", 8, 5, 1), table.unpack(list) }
end
local four = function(merge)
	return { at("h1", "pizza", 6, 5, 5, merge), at("h2", "pizza", 7, 5, 5), at("h3", "pizza", 6, 6, 5), at("h4", "pizza", 7, 6, 5) }
end
-- What's done, and how the town is before and after.
local SCENES = {
	{ name = "placed", kind = "drop", was = {}, now = { at("p", "pizza", 6, 5, 4) } },
	{ name = "moved", kind = "drop", was = { at("p", "pizza", 6, 5, 4) }, now = { at("p", "pizza", 7, 5, 4) } },
	{ name = "upgraded", kind = "grow", was = { at("h", "house", 6, 5, 6) }, now = { at("h", "house", 6, 5, 7) } },
	{ name = "merged", kind = "drop", was = four(nil), now = four(2) },
}

local parts, frames, cams, puffs, fades = {}, {}, {}, {}, {}
local function film(list, from, n, step)
	local first = #parts
	for _, d in list do
		table.insert(parts, Gui.partOf(d))
	end
	for i = 1, n do
		local f = from + i
		now = f / FPS
		if step then
			BuildLand.step(1 / FPS)
		end
		local row = frames[f] or {}
		frames[f] = row
		for j, d in list do
			for c, v in { d.CFrame:GetComponents() } do
				row[(first + j - 1) * 12 + c] = math.round(v * 1000) / 1000
			end
		end
		local faded = {}
		for j, d in list do
			if d.Name == "Lot" then
				-- (Lune only knows a part's LocalTransparencyModifier once it's been set.)
				local ok, v = pcall(function()
					return d.LocalTransparencyModifier
				end)
				faded[tostring(first + j - 1)] = if ok then v else 0
			end
		end
		fades[f] = faded
		local dust = {}
		for k = #air, 1, -1 do
			local a = air[k]
			local u = (now - a.born) / a.life
			if u >= 1 then
				table.remove(air, k)
			else
				a.v = a.v * (0.5 ^ (a.drag / FPS)) + a.up / FPS
				a.at += a.v / FPS
				table.insert(dust, { at = { a.at.X, a.at.Y, a.at.Z }, size = along(a.size, u), alpha = 1 - along(a.clear, u), turn = a.turn, colour = a.colour })
			end
		end
		puffs[f] = dust
	end
end

local mid = view:tileToWorld(6.6, 5)
if out then
	-- The lawn.
	local d = Instance.new("Part")
	d.Size, d.Color, d.CFrame = Vector3.new(700, 0.02, 700), Color3.fromHex("#86b357"), CFrame.new(mid.X, 0.1, mid.Z)
	film({ d }, 0, 0)
	parts[1].size = { 700, 0.02, 700 }
end
local total = 0
for _, s in SCENES do
	town(around(s.was))
	assert(#BuildLand._ones == 0, "nothing lands by itself")
	local before = partsOf()
	local from = total
	if out then
		film(before, from, 40)
	end
	BuildLand.expect("moveBuilding")
	town(around(s.now))
	assert(#BuildLand._ones == 1, `{s.name}: {#BuildLand._ones} moving`)
	local o = BuildLand._ones[1]
	assert(o.kind == s.kind, `{s.name}: {o.kind}`)
	assert(#o.parts > 3 and BuildLand.moving(o.parts[1]))
	local rest, hit = table.clone(o.rest), o.model.Hit.CFrame
	print(`{s.name}: {o.kind} {string.format("%.1f", o.far)} studs, {#o.parts} parts, {string.format("%.1f", o.model:GetAttribute("Height"))} tall`)
	emitted = 0
	if not out then
		-- (What it's dressed in, client/TownDetail: worked out on the way as it is in its place, and goes along.)
		for _ = 1, 9 do
			BuildLand.step(1 / FPS)
		end
		assert(math.abs(BuildLand.off(o.model)) > 0.2, "on its way")
		local on = planOf(o.model)
		local off = BuildLand.off(o.model)
		local dress = dressing(o.model)
		BuildLand.ride(o.model, dress)
		assert(math.abs(dress.Chimney.CFrame.Position.Y - 20 - off) < 1e-3, "goes along")
		for _ = 1, 80 do
			BuildLand.step(1 / FPS)
		end
		assert(math.abs(dress.Chimney.CFrame.Position.Y - 20) < 1e-3, "and is put in its place")
		assert(#on > 50 and on == planOf(o.model), `{s.name}: dressed differently on the way`)
	elseif out then
		film(partsOf(), from + 40, 80, true)
	else
		for _ = 1, 80 do
			BuildLand.step(1 / FPS)
		end
	end
	assert(#BuildLand._ones == 0 and emitted > 0)
	for i, p in o.parts do
		assert(p.CFrame == (rest[i] or o.rest[i]), "in its place again")
	end
	assert(o.model.Hit.CFrame == hit)
	total += 120
	-- (Drawn again with nothing of yours behind it.)
	BuildLand._late()
end
-- Cleared away: it sinks; the server takes it once it's down. (And back, if it never does.)
do
	local have = view.buildings["h1"]
	local m = have.model
	local before = partsOf()
	local from = total
	if out then
		film(before, from, 40)
	end
	local rest = before[1].CFrame
	local dress = dressing(m)
	TownDetail.on = function()
		return { dress }
	end
	local secs = BuildLand.sink(m)
	assert(secs > 0.2 and #BuildLand._ones == 1)
	local o = BuildLand._ones[1]
	local n = math.ceil(secs * FPS)
	if out then
		film(before, from + 40, n, true)
	else
		for _ = 1, n do
			BuildLand.step(1 / FPS)
		end
	end
	for i, p in o.parts do
		assert(p.CFrame.Position.Y + p.Size.Magnitude / 2 < o.rest[i].Position.Y, "down")
		assert(p.CFrame.Position.Y < 3, "out of sight")
	end
	if out then
		town(around({}))
		BuildLand.step(1 / FPS)
		film(partsOf(), from + 40 + n, 110 - n, true)
	else
		for _ = 1, 200 do
			BuildLand.step(1 / FPS)
		end
		assert(before[1].CFrame == rest)
	end
	assert(#BuildLand._ones == 0)
	total += 150
end
print("checks ok")
if not out then
	return
end
for f = 1, total do
	local row = frames[f] or {}
	frames[f] = row
	for p = 0, #parts - 1 do
		if not row[p * 12 + 1] then
			-- (Not there in this frame.)
			for c, v in { 0, -900, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 } do
				row[p * 12 + c] = v
			end
		end
	end
	for c, v in { mid.X, 0.1, mid.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1 } do
		row[c] = v
	end
	cams[f] = { from = { mid.X + 55, 62, mid.Z + 85 }, at = { mid.X, 9, mid.Z } }
end
fs.writeFile(out, serde.encode("json", { fps = FPS, parts = parts, frames = frames, cams = cams, puffs = puffs, fades = fades, width = 110 }))
print(`filmed {total} frames, {#parts} parts`)
