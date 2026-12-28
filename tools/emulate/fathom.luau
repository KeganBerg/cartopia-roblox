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
-- GATE=1: the tunnel's mouth in the Seaport's yard instead, in its own frame (GATE=open: the shutter up).
local gate = process.env.GATE
if gate then
	local Gate, Harbour = emu.require(RS.Shared.FathomGate), emu.require(RS.Shared.Harbour)
	local yard = {}
	Harbour.build(yard, function() end, false)
	for _, p in yard do
		local at = CFrame.Angles(0, -math.pi / 2, 0) * CFrame.new(-Gate.U, -Harbour.G, -Gate.V)
		if p.lod ~= "mid" and (Vector3.new(p.u - Gate.U, 0, p.v - Gate.V)).Magnitude < 110 then
			draw(p, at, true)
		end
	end
	draw({ n = "Quay", s = "Block", u = 0, y = -0.5, v = 0, w = 400, h = 1, d = 400, c = "#8f8f88", m = "Cobblestone" }, CFrame.new(0, 0, 0))
	for _, p in Gate.pieces() do
		if p.lod ~= "mid" then
			draw(p, CFrame.new(0, 0, 0), true)
		end
	end
	for _, p in if gate == "open" then {} else Gate.shutter() do
		draw(p, CFrame.new(0, 0, 0), true)
	end
end
-- SLEEPER=<0 to 1>: the Sleeper's cavern, its eyes that far open (heights over its own floor).
local deep = nil
local open = tonumber(process.env.SLEEPER or "")
if open then
	gate = "sleeper"
	local S = emu.require(RS.Shared.FathomSleeper)
	local F = emu.require(RS.Shared.FathomKit)
	deep = S.LOOK
	local at = CFrame.new(S.AT.a, 0, S.AT.b)
	local function all(list, frame)
		for _, p in list do
			if p.tag == "eye" and p.n == "SleeperEye" and open > 0.2 then
				p.m = "Neon"
			end
			draw(p, frame, true)
		end
	end
	all(S.cavern(), CFrame.new(0, 0, 0))
	all(S.body(), at)
	all(S.rod(), at)
	all(S.lure(), CFrame.new(S.LURE.a, S.LURE.y, S.LURE.b))
	for _, e in S.EYES do
		for _, upper in { true, false } do
			local dy, dz = S.lidAt(upper, open)
			all(S.lid(upper), at * CFrame.new(e.u, e.y + dy, e.z + dz))
		end
	end
	all(S.landing(), CFrame.new(S.START.a, 0, S.START.b))
	local v2 = {}
	F.vent(v2, 0, 0, 0)
	all(v2, CFrame.new(S.VENTS[2].a, 0, S.VENTS[2].b))
	all(S.switch(), CFrame.new(S.SWITCH.a, 0, S.SWITCH.b) * CFrame.Angles(0, math.pi / 2, 0))
	all(S.lever(), CFrame.new(S.SWITCH.a, 6.8, S.SWITCH.b))
end
-- ESCAPE=<s>: the way out, seen from u = eye.X, y = eye.Y, back (+) or on (-) eye.Z along it; LIT=1 after.
local along = tonumber(process.env.ESCAPE or "")
if along then
	gate = "escape"
	local E = emu.require(RS.Shared.FathomEscape)
	deep = { ambient = if process.env.LIT then "#c9c4b4" else "#8f9aa0", fog = "#0d1a20", from = 60, to = 420 }
	local lit = process.env.LIT ~= nil
	local a0, y0, b0, yaw0 = E.at(along)
	local home = CFrame.new(a0, y0, b0) * CFrame.Angles(0, yaw0, 0)
	local function frame(s)
		local a, y, b, yaw = E.at(s)
		return home:Inverse() * (CFrame.new(a, y, b) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(E.PITCH, 0, 0))
	end
	local function all(list, at)
		for _, p in list do draw(p, at, true) end
	end
	for i = 0, E.COUNT - 1 do
		local s = (i + 0.5) * E.STEP
		if math.abs(s - along - 120) < 300 then all(E.bay(i, lit), frame(s)) end
	end
	all(E.dark(lit), frame(math.min(along + 432, E.LENGTH)))
	for _, q in E.BLOCKS do
		if not lit and math.abs(q.s - along - 120) < 300 then all(E.block(q), frame(q.s)) end
	end
	for n, d in E.DOORS do
		if math.abs(d - along - 120) < 300 then all(E.frame(n, false), frame(d)) end
	end
	all(E.frame(3, true), frame(E.OUT))
	all(E.mouth(), frame(E.LENGTH))
	if process.env.WAVE then
		all(E.surge(), frame(along - tonumber(process.env.WAVE)))
		all(E.wash(), frame(along - tonumber(process.env.WASH or process.env.WAVE)))
	end
end
-- EXIT=1: where it comes up on Mango Key, in its own frame (EXIT=open: its shutter up).
if process.env.EXIT then
	gate = "exit"
	local X = emu.require(RS.Shared.FathomExit)
	local I = emu.require(RS.Shared.Island)
	for _, p in X.pieces() do draw(p, CFrame.new(0, 0, 0), true) end
	if process.env.EXIT ~= "open" then
		for _, p in X.shutter() do draw(p, CFrame.new(0, 0, 0), true) end
	end
	for _, p in X.board() do draw(p, CFrame.new(X.OUTWARD - I.ROAD_HALF - 5, 3, -16), true) end
	for u = -98, 60, 4 do
		for v = -70, 70, 14 do
			local x, z = X.toWorld(u, v)
			local h = I.sample(x, z).h
			draw({ n = "Sand", s = "Block", u = u, y = h - X.Y - 2, v = v, w = 4, h = 4, d = 14, c = if u > X.OUTWARD - 14 and u < X.OUTWARD + 14 then "#50585c" elseif h < 0.3 then "#4fb8c8" else "#e8d7a4", m = "Sand" }, CFrame.new(0, 0, 0), true)
		end
	end
end
-- TRENCH=<user id>: that player's maze (heights over its own floor), PING seconds after a horn at the eye.
local trench = tonumber(process.env.TRENCH or "")
if trench then
	gate = "trench"
	local Trench = emu.require(RS.Shared.FathomTrench)
	local F = emu.require(RS.Shared.FathomKit)
	deep = emu.require(Client.FathomTrench).LOOK
	local m = Trench.maze(trench)
	local ping = tonumber(process.env.PING or "-1")
	local wide = Trench.N * Trench.CELL
	local ca, cb = Trench.A0 + wide / 2, Trench.B0 + wide / 2
	for _, q in { { y = -2, c = "#26363b" }, { y = Trench.HIGH + 2, c = "#16242a" } } do
		if q.y < 0 or eye.Y < Trench.HIGH then
			draw({ n = "Slab", s = "Block", u = 0, y = q.y, v = 0, w = wide + 20, h = 4, d = wide + 20, c = q.c, m = "Slate" }, CFrame.new(ca, 0, cb), true)
		end
	end
	for i, w in Trench.walls(m) do
		local at = Vector3.new(w.a, 0, w.b)
		for _, p in Trench.wall(i) do
			if p.tag == "line" then
				p.t = 1 - Trench.bright((at - Vector3.new(eye.X, 0, eye.Z)).Magnitude, ping)
			end
			draw(p, CFrame.new(at) * CFrame.Angles(0, if w.turned then math.pi / 2 else 0, 0), true)
		end
	end
	for i, e in Trench.ends(m) do
		local a, b = Trench.at(e.cell)
		for _, p in Trench.end_(i) do
			draw(p, CFrame.new(a, 0, b) * CFrame.Angles(0, math.atan2(-Trench.STEP[e.way][1], -Trench.STEP[e.way][2]), 0), true)
		end
		print("end", i, a, b, e.way)
	end
	for _, c in { m.start, m.air[1], m.air[2] } do
		local a, b = Trench.at(c)
		local list = if c == m.start then Trench.landing() else {}
		if c ~= m.start then
			F.vent(list, 0, 0, 0)
		end
		for _, p in list do
			draw(p, CFrame.new(a, 0, b), true)
		end
	end
	local ga, gb = Trench.at(m.gear)
	print("start", Trench.at(m.start))
	print("gear", ga, gb, "facing", Trench.facing(m, m.start), #m.way)
	for _, p in Trench.gearStand() do
		draw(p, CFrame.new(ga, 0, gb), true)
	end
	for _, p in emu.require(RS.Shared.FathomPlaces).gear(1.25) do
		draw(p, CFrame.new(ga, 5.4, gb), true)
	end
	table.insert(lights, { d = 0, kind = "PointLight", at = { eye.X + ahead.X * 14, 5, eye.Z + ahead.Z * 14 }, color = "cfe9ff", range = 30, brightness = 0.35 })
	if ping >= 0 then
		table.insert(lights, { d = 0, kind = "PointLight", at = { eye.X, 6, eye.Z }, color = "5ff0dc", range = 60, brightness = 0.7 })
	end
end
for _, s in if gate then {} else Town.spots() do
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
-- What client/FathomLife moves, where it is at T seconds.
if not gate then
	local Life = emu.require(RS.Shared.FathomLife)
	local L = emu.require(Client.FathomLife)
	local home = CFrame.new(-Fathom.X, -Fathom.Y, -Fathom.Z)
	local T = tonumber(process.env.T or "20")
	local function all(list, frame)
		for _, p in list do
			draw(p, home * frame, true)
		end
	end
	for k, q in Life.SHOALS do
		for i = 1, q.n do
			all(Life.fish(k), L.frameOf(Life.fishAt(k, i, T)))
		end
	end
	for k in Life.JELLIES do
		all(Life.jelly(k), L.frameOf((Life.jellyAt(k, T))))
	end
	for k = 1, Life.RAYS do
		local p, beat = Life.rayAt(k, T)
		all(Life.rayBody(), L.frameOf(p))
		for e2 = -1, 1, 2 do
			local wing, tip = L.wingFrames(L.frameOf(p), e2, beat)
			all(Life.rayWing(e2, false), wing)
			all(Life.rayWing(e2, true), tip)
		end
	end
	local p, beat = Life.turtleAt(T)
	all(Life.turtle(), L.frameOf(p))
	for e2 = -1, 1, 2 do
		all(Life.flipper(e2), L.flipperFrame(L.frameOf(p), e2, beat))
	end
end
if not gate then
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
	-- (OPEN=<0 to 1>: the Sea Gate's door that far aside as client/FathomEscape rolls it, and the sheet off
	-- the stand once it's all the way.)
	local aside = tonumber(process.env.OPEN or "0")
	local e = aside * aside * (3 - 2 * aside)
	for _, p in Places.gateDoor() do
		draw(p, CFrame.new(G.a, Places.GATE_Y, G.b) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(40 * e, 0, 3.4 * math.min(1, e * 6)) * CFrame.Angles(0, 0, -40 * e / Places.GATE_R), true)
	end
	local Glass = emu.require(RS.Shared.FathomGlass)
	for k in Glass.CROSS do
		local a, b = Glass.vaneAt(k)
		for _, p in Glass.vane() do
			draw(p, CFrame.new(a, Glass.VANE_Y, b), true)
		end
	end
	for _, p in Places.gear(1.25) do
		draw(p, CFrame.new(Glass.GEAR.a, Glass.GEAR.y, Glass.GEAR.b) * CFrame.Angles(0, 0.5, 0), true)
	end
	-- Lantern Street: every shoal in its hole (LIT=1: in their lamps), the eel EEL studs round.
	local Street = emu.require(RS.Shared.FathomStreet)
	local lit, T = process.env.LIT ~= nil, tonumber(process.env.T or "20")
	local run = Street.run(7, if lit then { true, true, true } else {})
	for k, sh in run.shoals do
		local mid = Vector3.new(sh.at.a, sh.at.y, sh.at.b)
		for i = 1, Street.N do
			local x, y, z, yaw = Street.fishAt(k, i, T, sh.wide)
			for _, p in Street.fish(k) do
				draw(p, CFrame.new(mid + Vector3.new(x, y, z)) * CFrame.Angles(0, yaw, 0), true)
			end
		end
		local q = Street.KINDS[k]
		if lit then
			for _, p in Street.flame(k) do
				draw(p, CFrame.new(q.a, 0, q.b), true)
			end
		else
			for _, p in Street.mark(k) do
				draw(p, CFrame.new(mid + Vector3.new(0, 5.6, 0)) * CFrame.Angles(0, math.atan2(mid.X - eye.X, mid.Z - eye.Z), 0), true)
			end
		end
		local d = (mid - eye).Magnitude
		table.insert(lights, { d = d - 1000, kind = "PointLight", at = { mid.X, mid.Y, mid.Z }, color = string.sub(q.c, 2), range = if lit then 60 else 26, brightness = 0.7 })
	end
	local S0 = tonumber(process.env.EEL or "120")
	local Eel, home2 = emu.require(Client.FathomStreet), CFrame.new(-Fathom.X, -Fathom.Y, -Fathom.Z)
	for i = 0, Street.LENGTHS do
		local frame = home2 * Eel.eelFrame(S0, i)
		for _, p in if i == 0 then Street.eelHead() else Street.eelBody(i) do
			draw(p, frame, true)
		end
	end
	-- Rising Roads: a player's own (LEVEL=1: levelled).
	local Pumps = emu.require(RS.Shared.FathomPumps)
	local at = if process.env.LEVEL then table.create(6, Pumps.RIGHT) else (Pumps.start(7))
	for i = 1, Pumps.PIECES do
		local frame = CFrame.new(Pumps.pieceAt(i), Pumps.Y[at[i]], Pumps.B)
		for _, list in { Pumps.piece(i), Pumps.lamp() } do
			for _, p in list do
				if p.n == "LevelLamp" and at[i] == Pumps.RIGHT then
					p.c = "#6ff2c0"
				end
				draw(p, frame, true)
			end
		end
	end
	for k = 1, #Pumps.LIFTS do
		local a, b = Pumps.pumpAt(k)
		for _, p in Pumps.handle() do
			draw(p, CFrame.new(a, 3.2, b + 2.3), true)
		end
	end
	for i = 1, Pumps.PRESSURE do
		local u, dy = Pumps.bulb(i)
		draw({ n = "PressureLamp", s = "Ball", u = 0, y = 0, v = 0, w = 1.7, h = 1.7, d = 1.7, c = if i < 7 then "#7ff0ff" else "#21434c", m = if i < 7 then "Neon" else "SmoothPlastic" }, CFrame.new(Pumps.BOARD.a + u, Pumps.BOARD.y + dy, Pumps.BOARD.b + 0.7), true)
	end
	for _, p in Places.gear(1.25) do
		draw(p, CFrame.new(Pumps.GEAR.a, Pumps.GEAR.y, Pumps.GEAR.b) * CFrame.Angles(0, 0.5, 0), true)
	end
	-- (GEARS=1: all four in their seats.)
	if process.env.GEARS then
		local D, S = Fathom.DOME, Places.SLOTS
		for i = 0, 3 do
			local an, a2 = i * math.pi / 2, i * math.pi / 2 + math.pi / 4
			for _, p in Places.gear(0.88) do
				draw(p, CFrame.new(D.a + S.u + math.sin(an) * 4.7, S.y + math.cos(an) * 4.7, D.b + S.v - 0.45), true)
			end
			for _, p in Places.gear(1.3) do
				draw(p, CFrame.new(G.a, Places.GATE_Y, G.b) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(math.sin(a2) * Places.GATE_SEATS, math.cos(a2) * Places.GATE_SEATS, -2.9), true)
			end
		end
	end
	if aside < 1 then
		for _, p in Places.sheet() do
			draw(p, CFrame.new(0, 0, 0), true)
		end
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
	room = if deep then { ambient = string.sub(deep.ambient, 2), strength = 3 } elseif gate then { ambient = "b8c4cc", strength = 3 } else { ambient = string.sub(L.ambient, 2), strength = 3 },
	fog = if deep then { color = string.sub(deep.fog, 2), start = deep.from, ["end"] = deep.to } elseif gate then { color = "a9c4d6", start = 300, ["end"] = 900 } else { color = string.sub(L.fog, 2), start = L.from, ["end"] = L.to },
}))
fs.writeFile(args[4] .. ".cam", serde.encode("json", {
	from = { eye.X, eye.Y, eye.Z },
	at = { look.X, look.Y, look.Z },
	fov = 60,
	near = 1,
	far = 2500,
}))
