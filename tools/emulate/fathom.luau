--!nocheck
-- Fathom, the town on the sea floor (shared/FathomTown), round a camera as client/Farmland would
-- have it, in client/Fathom's light, for tools/emulate/render.mjs. A car is drawn as plain blocks.
--
--   lune run tools/emulate/fathom.luau build/place.rbxl <a,y,b> <a,y,b looked at> <out.json> [car: a,y,b,yaw]
--   node tools/emulate/render.mjs <web repo> <out.json> <out.png>

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local args = process.args

local function nums(text)
	local out = {}
	for n in string.gmatch(text, "[^,]+") do
		table.insert(out, tonumber(n))
	end
	return out
end
local emu = Emu.load(args[1])
local RS = emu.game:GetService("ReplicatedStorage")
local Client = emu.game:GetService("StarterPlayer").StarterPlayerScripts.Client
emu.game:GetService("Players").LocalPlayer = roblox.Instance.new("Player")
local Fathom = emu.require(RS.Shared.Fathom)
local Town = emu.require(RS.Shared.FathomTown)
local Farmland = emu.require(Client.Farmland)
local Gui = require("./gui")

local e, l = nums(args[2]), nums(args[3])
local eye, look = Vector3.new(e[1], e[2], e[3]), Vector3.new(l[1], l[2], l[3])
local ahead = (look - eye).Unit
local parts, lights = {}, {}
-- (Everything in the town's own frame, near the middle of the world: the renderer's floats are coarse.)
local function draw(p, frame, near)
	if (p.t or 0) >= 1 or p.who then
		return
	end
	local part = Farmland.make(p, frame)
	if part and part.Transparency < 1 then
		table.insert(parts, Gui.partOf(part))
		if p.light and near then
			local at = part.CFrame.Position
			table.insert(lights, { d = (at - eye).Magnitude, kind = "PointLight", at = { at.X, at.Y, at.Z }, color = string.sub(p.light.colour, 2), range = p.light.range, brightness = p.light.brightness * 0.3 })
		end
	end
end
for _, s in Town.spots() do
	local at = Vector3.new(s.a, s.y - Fathom.Y - 0.6, s.b)
	local d = (at - eye).Magnitude
	if s.kind == "seabed" or d < 640 and (d < 300 or (at - eye).Unit:Dot(ahead) > 0.2) then
		local frame = CFrame.new(at) * CFrame.Angles(0, s.yaw, 0)
		local close = d < (s.close or 170)
		for _, p in s.make() do
			local keep = if close then p.lod ~= "mid" and (p.lod ~= "fine" or d < (if s.wide then 200 else 110)) else p.lod == "mid" or p.lod == "both"
			if keep then
				draw(p, frame, close)
			end
		end
	end
end
-- What client/FathomLife moves, where it starts.
do
	local Places = emu.require(RS.Shared.FathomPlaces)
	local W, K, G = Fathom.WHEEL, Fathom.CAROUSEL, Fathom.GATE
	local hub = CFrame.new(W.a, Places.HUB - 0.3, W.b)
	for _, p in Places.wheelRim() do
		draw(p, hub, true)
	end
	for i = 0, Places.CABINS - 1 do
		local an = i * 2 * math.pi / Places.CABINS
		for _, p in Places.cabin(i) do
			draw(p, hub * CFrame.new(math.sin(an) * W.r, math.cos(an) * W.r, 0), true)
		end
	end
	local _, turn = Places.carousel()
	for _, p in turn do
		draw(p, CFrame.new(K.a, -0.3, K.b), true)
	end
	for _, p in Places.gateDoor() do
		draw(p, CFrame.new(G.a, Places.GATE_Y, G.b) * CFrame.Angles(0, math.pi / 2, 0), true)
	end
	for _, p in Places.sheet() do
		draw(p, CFrame.new(0, 0, 0), true)
	end
end
if args[5] then
	local c = nums(args[5])
	local frame = CFrame.new(c[1], c[2], c[3]) * CFrame.Angles(0, c[4], 0)
	for _, p in {
		{ n = "Car", s = "Block", u = 0, y = 1.7, v = 0, w = 6.4, h = 1.8, d = 13.4, c = "#e53935" },
		{ n = "Car", s = "Block", u = 0, y = 3.2, v = 0.6, w = 5.4, h = 1.5, d = 6, c = "#1b2b36" },
	} do
		draw(p, frame)
	end
end
-- The light on the water far overhead, as client/Fathom hangs it.
table.sort(lights, function(a, b)
	return a.d < b.d
end)
local kept = {}
for i = 1, math.min(#lights, tonumber(process.env.LIGHTS or "14")) do
	kept[i] = lights[i]
end
local L = Fathom.LOOK
print(#parts, "parts", #lights, "lights")
fs.writeFile(args[4], serde.encode("json", {
	parts = parts,
	lights = kept,
	room = { ambient = string.sub(L.ambient, 2), strength = 3 },
	fog = { color = string.sub(L.fog, 2), start = L.from, ["end"] = L.to },
}))
fs.writeFile(args[4] .. ".cam", serde.encode("json", {
	from = { eye.X, eye.Y, eye.Z },
	at = { look.X, look.Y, look.Z },
	fov = 60,
	near = 1,
	far = 2500,
}))
