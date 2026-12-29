--!nocheck
-- A room of Canary Deep (shared/MineRooms) as a scene for tools/emulate/render.mjs: from anywhere, or
-- from the cart's own camera somewhere along a line.
--
--   lune run tools/emulate/mine.luau <room> <out.json> <u,y,v> <u,y,v looked at>
--   lune run tools/emulate/mine.luau <room> <out.json> <line> <studs along it>
--   node tools/emulate/render.mjs <folder with three> <out.json> <out.png>

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local Emu = require("./roblox")
local emu = Emu.load("build/place.rbxl")
local S = emu.game:GetService("ReplicatedStorage").Shared
local Rooms, Kit, Track, Mine = emu.require(S.MineRooms), emu.require(S.MineKit), emu.require(S.MineTrack), emu.require(S.Mine)
local args = process.args
local id = args[1]

local parts, lights = {}, {}
local eye, look
local function hexless(c)
	return (string.gsub(c, "#", ""))
end
local function add(list, frame)
	for _, p in list do
		local cf = frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0) * CFrame.Angles(p.rx or 0, 0, 0)
		local x, y, z, a, b, c, d, e, f, g, h, i = cf:GetComponents()
		if p.light then
			table.insert(lights, { d = (cf.Position - eye).Magnitude, kind = "PointLight", at = { x, y, z }, color = hexless(p.light.colour), range = p.light.range, brightness = p.light.brightness * 0.55 })
		end
		if (p.t or 0) < 1 or p.text then
			table.insert(parts, {
				shape = if p.s == "Egg" then "ellipsoid" else p.s,
				cf = { x, y, z, a, b, c, d, e, f, g, h, i },
				size = { p.w, p.h, p.d },
				color = hexless(p.c),
				transparency = p.t or 0,
				material = p.m,
				text = if p.text then { text = p.text, fg = hexless(p.tc or "#ffffff"), bg = hexless(p.c), clear = true, face = "Front", font = "LuckiestGuy" } else nil,
			})
		end
	end
end
local function nums(t)
	local out = {}
	for n in string.gmatch(t, "[^,]+") do
		table.insert(out, tonumber(n))
	end
	return Vector3.new(out[1], out[2], out[3])
end
local g = Track.GALLERIES[id] or (id == "climb" and Track.CLIMB) or nil
local cart
if string.find(args[3], ",") then
	eye, look = nums(args[3]), nums(args[4])
	if process.env.CART and g then
		local e, s = string.match(process.env.CART, "(%w+)@([%d.]+)")
		cart = { g.edges[e], tonumber(s) }
	end
else
	cart = { if id == "deep" then Track.DEEP[args[3]] else g.edges[args[3]], tonumber(args[4]) }
end
local at
if cart then
	local u, y, v, yaw, climb = Track.at(cart[1], cart[2])
	at = CFrame.new(u, y + 0.97, v) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(climb, 0, 0)
	if not eye and id == "deep" then
		eye, look = Vector3.new(0, 14, 40), Vector3.new(0, 5.5, -26)
	elseif not eye then
		eye = (at * CFrame.new(0, 11, 17)).Position
		look = (at * CFrame.new(0, 3, -22)).Position
	end
end
if id == "lamp" then
	local C = Rooms.LAMP.cart
	at = CFrame.new(C.u, C.y + 0.97, C.v) * CFrame.Angles(0, math.pi / 2, 0)
end
add(Rooms.pieces(id), CFrame.identity)
if at then
	add(Kit.cart(), at)
	local K = Kit.CAGE_AT
	add(Kit.canary(), if id == "lamp" then CFrame.new(Rooms.LAMP.cage.u, Rooms.LAMP.cage.y, Rooms.LAMP.cage.v) else at * CFrame.new(K[1], K[2], K[3]))
	table.insert(lights, { d = 0, kind = "SpotLight", at = { (at * CFrame.new(0, 4, -5)).Position.X, (at * CFrame.new(0, 4, -5)).Position.Y, (at * CFrame.new(0, 4, -5)).Position.Z }, dir = { at.LookVector.X, at.LookVector.Y, at.LookVector.Z }, angle = 70, color = "ffe6b0", range = 60, brightness = 2 })
end
if g then
	-- RUSH=<week>: that week's Gem Rush gems, if they lie here (client/GemRush.lay).
	if process.env.RUSH then
		local Rush, RushC = emu.require(S.GemRush), emu.require(emu.game:GetService("StarterPlayer").StarterPlayerScripts.Client.GemRush)
		for name, gems in Rush.layout(tonumber(process.env.RUSH) :: number).gems do
			for _, gem in gems do
				local u, y, v, yaw = Track.at(g.edges[name], gem.s)
				add(RushC.pieces(gem.k, id), CFrame.new(u, y + 0.97 + (if gem.k == "low" then Rush.LOW else Rush.HIGH), v) * CFrame.Angles(0, yaw, 0))
			end
		end
	end
	local T = tonumber(process.env.T) or 0.9
	for name, e in g.edges do
		for _, q in e.things do
			if q.k == "hammer" then
				local u, y, v, yaw = Track.at(e, q.s)
				add(Kit.hammer(), CFrame.new(u, y + 1 + Track.stamp(q, T) * Kit.STAMP_UP, v) * CFrame.Angles(0, yaw, 0))
			end
		end
		if e.L then
			local u, y, v, yaw = Track.at(e, e.len - 4)
			add(Kit.arrow(), CFrame.new(u, y + 13, v) * CFrame.Angles(0, yaw, 0))
		end
	end
end
local DeepM = emu.require(S.MineDeep)
if id == "deep" then
	add(DeepM.fork(Mine.fork(tonumber(process.env.UID) or 7, tonumber(process.env.SEED) or 3, tonumber(process.env.N) or 7)), CFrame.identity)
elseif id == "car" then
	local order, level = Mine.pile(7)
	add(DeepM.rests(order, level), CFrame.identity)
	for _, i in order do
		local u, y, v, turn = DeepM.beamAt(i, level[i])
		add(DeepM.beam(i), CFrame.new(u, y, v) * CFrame.Angles(0, turn, 0))
	end
elseif id == "climb" then
	local k0 = math.floor(cart[2] / DeepM.CHUNK) + 1
	for k = math.max(1, k0 - 2), math.min(DeepM.CHUNKS, k0 + 10) do
		add(DeepM.chunk(k), CFrame.identity)
	end
	for _, q in Track.CLIMB.edges.up.things do
		if q.k == "split" then
			add(DeepM.split(q, "L"), CFrame.identity)
		end
	end
end
if id == "sump" then
	local W = Rooms.WHEEL
	local T = tonumber(process.env.T) or 0.9
	add(Rooms.wheel(), CFrame.new(W.u, W.y, W.v) * CFrame.Angles(0, W.yaw, 0) * CFrame.Angles(0, 0, (T / W.thing.T + W.thing.ph) * math.pi / 2))
end
print(id, #parts, "parts", #lights, "lights")
-- (As the game's lights count: the nearest dozen.)
table.sort(lights, function(p, q)
	return p.d < q.d
end)
while #lights > (tonumber(process.env.LIGHTS) or 14) do
	table.remove(lights)
end
local L = Mine.LOOKS and Mine.LOOKS[id] or { ambient = "#8a7a6a", fog = "#1a1210" }
fs.writeFile(args[2], serde.encode("json", { parts = parts, lights = lights, room = { ambient = hexless(L.ambient), strength = 3 }, fog = { color = hexless(L.fog) }, camera = { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 70, near = 0.5 } }))
