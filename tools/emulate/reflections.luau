--!nocheck
-- A night drive past street lamps (client/Reflections): no lamp's light may switch on or off in
-- one go, one lamp made of several glowing pieces takes one light, and nothing shows by day.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/reflections.luau build/place.rbxl

local process = require("@lune/process")
local Emu = require("./roblox")
local R = require("@lune/roblox")
local V3, CF = R.Vector3, R.CFrame

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local ws = game.Workspace
local cam = ws.CurrentCamera or R.Instance.new("Camera")
cam.Parent = ws
ws.CurrentCamera = cam

local me = R.Instance.new("Player")
me.Name = "You"
me.Parent = game:GetService("Players")
game:GetService("Players").LocalPlayer = me
local Refl = emu.require(client.Reflections)
local clock = emu.require(game:GetService("ReplicatedStorage").Shared.Game.clock)

local phase = 0.5
clock.dayPhase = function()
	return phase
end
local TownWeather = emu.require(client.TownWeather)
local bad = 0
local function check(ok, msg)
	print((if ok then "  ok   " else "  FAIL ") .. msg)
	if not ok then
		bad += 1
	end
end

-- Two rows of lamps, 80 studs apart, each a glass and a bulb inside it.
for i = -2, 14 do
	for _, side in { -1, 1 } do
		for _, name in { "Glow", "Bulb" } do
			local p = R.Instance.new("Part")
			p.Name = name
			p.Material = R.Enum.Material.Neon
			p.Color = R.Color3.fromHex("#ffd9a0")
			p.Size = V3.new(1, 1, 1)
			p.CFrame = CF.new(side * 24 + (if name == "Bulb" then 0.5 else 0), 26, i * 80 + (if side == 1 then 30 else 0))
			p.Position = p.CFrame.Position -- (Lune doesn't derive it)
			p.Parent = ws
			Refl.add(p)
		end
	end
end
Refl.ground = function()
	return 0
end
-- (Lune has no raycasts. The lamps above stand in the open; one more hangs in a house by the road.)
local house = R.Instance.new("Part")
house.Name = "Lantern"
house.Material = R.Enum.Material.Neon
house.Color = R.Color3.fromHex("#ffcf70")
house.Size = V3.new(1, 1, 1)
house.CFrame = CF.new(0, 9, 400)
house.Position = house.CFrame.Position
house.Parent = ws
Refl.add(house)
Refl.indoor = function(p)
	return p == house
end
local room = house:Clone()
room.Name = "RoomLamp"

-- A street lamp that loaded by day (plain glass until dusk), a pier lantern with its own light, a
-- grid of four floodlights and a parked car's headlight, each away from the road above.
local extra = {}
local function lamp(name, x, z, made)
	local p = R.Instance.new("Part")
	p.Name = name
	p.Material = R.Enum.Material.Neon
	p.Color = R.Color3.fromHex("#ffd9a0")
	p.Size = V3.new(1, 1, 1)
	p.CFrame = CF.new(x, 26, z)
	p.Position = p.CFrame.Position
	if made then
		made(p)
	end
	p.Parent = ws
	table.insert(extra, p)
	return p
end
local dayLamp = lamp("Lamp", 5000, 0, function(p)
	p.Material = R.Enum.Material.SmoothPlastic
	p:SetAttribute("Night", "#ffd9a0")
end)
lamp("LanternGlass", 5400, 0, function(p)
	local l = R.Instance.new("PointLight")
	l.Brightness = 1.1
	l.Enabled = true
	l.Parent = p
end)
for i = 0, 3 do
	lamp("Lamp", 5800 + 13 * (i % 2), 13 * (i // 2))
end
lamp("Headlight", 6200, 0)
for _, p in extra do
	if Refl.isLamp(p) then
		Refl.add(p)
	end
end

local function lit()
	local out, n = {}, 0
	local f = ws:FindFirstChild("Reflections")
	for _, p in (if f then f:GetChildren() else {}) do
		local l = p:FindFirstChildOfClass("PointLight")
		if l and l.Brightness > 0.001 then
			local at = p.CFrame.Position
			local k = string.format("%d,%d", math.round(at.X / 4), math.round(at.Z / 4))
			out[k] = (out[k] or 0) + l.Brightness
			n += 1
		end
	end
	return out, n
end

for _, kind in { "high", "phone" } do
	Refl.budget = function()
		return Refl.BUDGET[kind]
	end
	phase = 0.5
	local function drive(z)
		cam.CFrame = CF.new(0, 12, z - 20)
		cam.Focus = CF.new(0, 4, z)
	end
	drive(0)
	for _ = 1, 60 do
		Refl.step(0.1)
	end
	local was = lit()
	local jump, most, doubled, inside = 0, 0, 0, 0
	-- 90 studs a second, a step every tenth of one.
	for z = 0, 800, 9 do
		drive(z)
		Refl.step(0.1)
		local now, n = lit()
		inside += if now["0,100"] then 1 else 0
		most = math.max(most, n)
		for k, b in now do
			jump = math.max(jump, math.abs(b - (was[k] or 0)))
			if b > Refl.LAMP.brightness * 1.05 then
				doubled += 1
			end
		end
		for k, b in was do
			jump = math.max(jump, math.abs(b - (now[k] or 0)))
		end
		was = now
	end
	print(kind, "most lights", most, "biggest change in a step", jump, "doubled", doubled)
	check(most > 0 and most <= Refl.BUDGET[kind].lights, kind .. ": lights within budget")
	check(jump < Refl.LAMP.brightness * 0.5, kind .. ": no lamp pops on or off")
	check(doubled == 0, kind .. ": one light a lamp")
	check(inside == 0, kind .. ": none for the lamp indoors")
	-- Wet-road streaks: there when wet, all gone once dry.
	local function total(x)
		cam.CFrame = CF.new(x, 12, -20)
		cam.Focus = CF.new(x, 4, 0)
		for _ = 1, 60 do
			Refl.step(0.1)
		end
		local sum = 0
		for _, b in (lit()) do
			sum += b
		end
		return sum
	end
	check(total(5000) == 0, kind .. ": a street lamp still off lights nothing")
	dayLamp.Material = R.Enum.Material.Neon
	local one = total(5000)
	check(one > 1, kind .. ": a street lamp that loaded by day lights the ground at night")
	dayLamp.Material = R.Enum.Material.SmoothPlastic
	check(total(5400) == 0, kind .. ": a lantern with its own light isn't lit twice")
	local four = total(5800)
	check(four > one * 0.5 and four < one * 1.6, kind .. string.format(": four floodlights together give %.1f lamps' light", four / one))
	check(total(6200) == 0, kind .. ": a parked car's headlight is no street lamp")
	drive(400)
	for _ = 1, 60 do
		Refl.step(0.1)
	end
	local was2 = Refl.ON.streaks
	Refl.ON.streaks = true
	local function beams()
		local c = 0
		for _, q in ws.Reflections:GetChildren() do
			local bm = q:FindFirstChildOfClass("Beam")
			if bm and bm.Enabled then
				c += 1
			end
		end
		return c
	end
	TownWeather.last = { weather = { wet = 1, cover = 0 } }
	Refl.step(0.1)
	local wetN = beams()
	check(wetN > 0 and wetN <= Refl.BUDGET[kind].streaks, kind .. ": streaks on a wet road (" .. wetN .. ")")
	TownWeather.last = { weather = { wet = 0, cover = 0 } }
	Refl.step(0.1)
	check(beams() == 0, kind .. ": no streaks on a dry road")
	Refl.ON.streaks = was2
	phase = 0
	for _ = 1, 60 do
		Refl.step(0.1)
	end
	local _, n = lit()
	check(n == 0, kind .. ": none by day")
end
check(Refl.isLamp(house) and not Refl.isLamp(room), "a furnished room's ceiling light is no street lamp")
-- What a lamp gives over different ground.
local function over(up, shade, isSnow)
	local pale, snow = {}, {}
	for i, o in Refl.AROUND do
		pale[i], snow[i] = shade, isSnow(o)
	end
	local q = Refl.pool(up, pale, snow)
	print(string.format("  up %d: %.2f of its light, range %.1f, moved %.1f", up, q.tone, q.range, q.off.Magnitude))
	return q
end
local road = over(12, 0.2, function()
	return false
end)
check(math.abs(road.tone - 1) < 1e-6 and road.range == Refl.LAMP.range, "full light at its usual height over asphalt")
local camp = over(4, 0.3, function()
	return true
end)
check(camp.tone * Refl.LAMP.brightness < 0.08, "a low lantern on snow barely adds to the moon")
local verge = over(12, 0.2, function(o)
	return o.X < 3 -- (a lamp on a snowy verge, the road to one side)
end)
check(verge.off.X > 5 and verge.tone > 0.5, "a lamp on a snowy verge lights the road beside it")
check(math.sqrt(verge.range ^ 2 - 144) < verge.off.X + 2.5, "and its light fades out by the snow")
local park = over(12, 0.2, function(o)
	return o.Z < -17
end)
check(park.tone > 0.9 and park.range < 24, "a car park lamp with snow beyond stops short of it")
print(if bad == 0 then "all ok" else bad .. " FAILED")
process.exit(if bad == 0 then 0 else 1)
