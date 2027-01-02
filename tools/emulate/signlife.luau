--!nocheck
-- A walk past lit shop signs at night (client/SignLife): their colour must come and go softly on the
-- sidewalk and stand on a wet road, never by day; a neon name stutters on at dusk and stays on; a faulty
-- letter keeps buzzing; a record turns.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/signlife.luau build/place.rbxl

local process = require("@lune/process")
local Emu = require("./roblox")
local R = require("@lune/roblox")
local V3, CF, Color3 = R.Vector3, R.CFrame, R.Color3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local client = emu.game:GetService("StarterPlayer").StarterPlayerScripts.Client
local ws = emu.game.Workspace
local cam = ws.CurrentCamera or R.Instance.new("Camera")
cam.Parent = ws
ws.CurrentCamera = cam
local bad = 0
local function check(ok, msg)
	print((if ok then "  ok   " else "  FAIL ") .. msg)
	bad += if ok then 0 else 1
end

local Farmland, Glow, Life = emu.require(client.Farmland), emu.require(client.StreetGlow), emu.require(client.SignLife)
local Lights = emu.require(client.WindowLights)
local night, wet = 1, 1
Glow.now = function()
	return night, wet
end
Lights.nightFor = function()
	return night > 0
end
Lights.lit = function()
	return night > 0
end
local folder = R.Instance.new("Folder")
folder.Parent = ws
-- Twenty real fronts along a street, records and neon among them.
local Storefront = emu.require(emu.game:GetService("ReplicatedStorage").Shared.Storefront)
local glows, spins, tubes, faulty = 0, 0, 0, 0
local record
local lit = {}
Life.lit = function()
	return lit
end
local kinds = { "vinyl", "games", "tea", "burgers", "bank" }
for i = 1, 20 do
	local out = {}
	Storefront.front(out, { face = { 0, -1 }, theta = 0, front = { i * 32, 0 }, w = 30, seed = 4000 + i, kind = kinds[i % 5 + 1] }, 0)
	for _, p in out do
		if p.signGlow or p.live or p.tube then
			local part = Farmland.make(p, CF.new(0, 0, 0))
			part.Parent = folder
			if p.signGlow then
				table.insert(lit, part)
			end
			glows += if p.signGlow then 1 else 0
			tubes += if p.tube then 1 else 0
			if p.live == "spin" then
				spins += 1
				record = part
			elseif p.live == "faulty" then
				faulty += 1
			end
		end
	end
end
print(`  {glows} signs with light, {tubes} tubes, {faulty} faulty, {spins} records`)
check(glows == 20, "every shop's sign lights its sidewalk")
check(spins > 0 and tubes > 0, "records and tubes")
if record then
	Life.add(record)
end

local DT = 1 / 30
local function at(x)
	cam.CFrame = CF.new(x, 9, -30)
	Life.step(DT)
	return Life.state()
end
local jump, last, most = 0, nil, { pools = 0, streaks = 0, lights = 0 }
for k = 0, 400 do
	local s = at(-120 + k * 2)
	if last and k > 30 then
		jump = math.max(jump, math.abs(s.shine - last))
	end
	last = s.shine
	for n in most do
		most[n] = math.max(most[n], s[n])
	end
end
print(`  most at once: {most.pools} pools, {most.streaks} streaks, {most.lights} lights; biggest step {math.round(jump * 100) / 100}`)
check(most.pools > 3 and most.pools <= 14 and most.streaks > 1 and most.lights == 2, "pools, streaks and lights within their budget")
check(jump < 0.3, "no jump on the sidewalk")
wet = 0
for _ = 1, 60 do
	at(200)
end
check(at(200).streaks == 0, "no streaks on a dry road")
night = 0
for _ = 1, 120 do
	at(200)
end
local s = at(200)
check(s.pools + s.streaks + s.lights == 0, "nothing by day")

local on, flips, was = 0, 0, nil
for k = 0, 3000 do
	local lit = Life.faulty(k / 30, 0.37)
	on += if lit then 1 else 0
	flips += if was ~= nil and lit ~= was then 1 else 0
	was = lit
end
print(`  a faulty letter: on {math.round(on / 30)}% of the time, {flips} flips in 100 s`)
check(on / 3000 > 0.6 and on / 3000 < 0.97 and flips > 15 and flips < 200, "a faulty letter is mostly on, and buzzes")
check(Life.catching(0) and not Life.catching(0.15) and Life.catching(0.85), "a tube stutters, then stays on")
if record then
	local a = record.CFrame
	cam.CFrame = CF.new(a.Position)
	Life.move(a.Position, 0.3)
	Life.move(a.Position, 0.8)
	check(a.UpVector:Dot(record.CFrame.UpVector) < 0.999, "the record turns")
end
print(if bad == 0 then "all ok" else bad .. " FAILED")
process.exit(if bad == 0 then 0 else 1)
