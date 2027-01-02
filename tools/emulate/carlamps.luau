--!nocheck
-- Cars' lamps at night (client/CarLamps): every car the game can build has headlights and tail lamps
-- to light, a driving car's glow after dark and a parked one's don't, and by day all are plain again.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/carlamps.luau build/place.rbxl

local process = require("@lune/process")
local Emu = require("./roblox")
local R = require("@lune/roblox")

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local me = R.Instance.new("Player")
me.Name = "You"
me.Parent = game:GetService("Players")
game:GetService("Players").LocalPlayer = me
local Models = game:GetService("ReplicatedStorage").Shared.Models
local Builder, Catalog = emu.require(Models.Builder), emu.require(Models.Catalog)
local bad = 0
local function check(ok, msg)
	print((if ok then "  ok   " else "  FAIL ") .. msg)
	if not ok then
		bad += 1
	end
end
local function lampsOf(m)
	local heads, tails = {}, {}
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p:HasTag("CarLamp") then
			table.insert(if p.Color:ToHex():lower() == "ff1744" then tails else heads, p)
		end
	end
	return heads, tails
end

local n, dim = 0, {}
for id in Catalog.TRIM do
	local m = if id:sub(1, 4) ~= "kit:" and id:sub(1, 3) ~= "cw_" then Builder.build(id) else nil -- (those are pieces of a workshop build)
	if m then
		n += 1
		local heads, tails = lampsOf(m)
		if #heads == 0 or #tails == 0 then
			table.insert(dim, `{id} ({#heads} head, {#tails} tail)`)
		end
	end
end
check(n > 0, `{n} cars built`)
print("  cars without both: " .. (if #dim == 0 then "none" else table.concat(dim, ", ")))

local CarLamps = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.CarLamps)
local drives, parked = Builder.build("gtr"), Builder.build("miata")
drives.Parent, parked.Parent = game.Workspace, game.Workspace
for _, m in { drives, parked } do
	for _, p in m:GetDescendants() do
		if p:HasTag("CarLamp") then
			CarLamps.add(p)
		end
	end
end
local kept = {} -- (a tail lamp changes colour when it's lit)
for _, m in { drives, parked } do
	kept[m] = { lampsOf(m) }
end
local function lit(m)
	local heads, tails = table.unpack(kept[m])
	return heads[1].Material.Name == "Neon" and tails[1].Material.Name == "Neon"
end
local function drive(by)
	for _, p in drives:GetDescendants() do
		if p:IsA("BasePart") then
			p.CFrame = R.CFrame.new(0, 0, by) * p.CFrame
		end
	end
end
CarLamps.step(0, 0)
drive(5)
CarLamps.step(0, 1)
check(not lit(drives), "plain by day, driving or not")
CarLamps.step(1, 2)
drive(5)
CarLamps.step(1, 3)
check(lit(drives) and not lit(parked), "at night the driving car's are lit, the parked one's aren't")
CarLamps.step(1, 20)
check(lit(drives), "still lit waiting at a red light")
CarLamps.step(1, 40)
check(not lit(drives), "dark once it's parked")
drive(5)
CarLamps.step(1, 41)
CarLamps.step(0, 42)
check(not lit(drives) and lampsOf(drives)[1].Material.Name == "SmoothPlastic", "plain again in the morning")

-- Brake lights (client/CarSignals): brighter than the lamps are at night, and theirs again after.
local CarSignals = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.CarSignals)
local tail, head = kept[drives][2][1], kept[drives][1][1]
local function hex(p)
	return p.Color:ToHex():lower()
end
CarSignals.brake(drives, true)
check(tail.Material.Name == "Neon" and hex(tail) ~= "ff1744" and head.Material.Name ~= "Neon", "brake lights by day, headlights off")
local bright = hex(tail)
CarSignals.brake(drives, false)
check(tail.Material.Name ~= "Neon" and hex(tail) == "ff1744", "off again, its own red")
drive(5)
CarLamps.step(1, 43)
local deep = hex(tail)
CarSignals.brake(drives, true)
check(deep ~= bright and hex(tail) == bright, "at night they brighten")
CarSignals.brake(drives, false)
check(hex(tail) == deep and tail.Material.Name == "Neon", "and dim again")
local f = { on = false, still = 0, t = 0 }
check(not CarSignals.feel(f, 30, 0, 0.1) and CarSignals.feel(f, 30, -20, 0.1) and CarSignals.feel(f, 20, -5, 0.1) and CarSignals.feel(f, 0, 0, 0.1), "on while slowing and while held at a light")
f = { on = false, still = 0, t = 0 }
check(not CarSignals.feel(f, 30, -12, 0.05) and not CarSignals.feel(f, 30, -2, 0.05) and not CarSignals.feel(f, 30, -12, 0.05) and CarSignals.feel(f, 30, -12, 0.05) and CarSignals.feel(f, 30, -2, 0.05), "a touch of the brakes doesn't flash them, and they don't flicker")
f = { on = true, still = 0, t = 0 }
check(not CarSignals.feel(f, 5, 10, 0.1) and not CarSignals.feel(f, 0, 0, 30), "off pulling away, and once parked")

-- Turn signals: on the car's own lamps, the right side, for every car there's a spot for.
local off, count = {}, 0
for id in Catalog.SIGNALS do
	local m = Builder.build(id)
	m.Parent = game.Workspace
	m:SetAttribute("Model", id)
	-- (A motorbike's bulbs are on stalks by its bars, back from its front wheel.)
	local lo, hi, wide = math.huge, -math.huge, 0
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			lo, hi = math.min(lo, p.CFrame.Position.Z - p.Size.Z / 2), math.max(hi, p.CFrame.Position.Z + p.Size.Z / 2)
			wide = math.max(wide, math.abs(p.CFrame.Position.X) + p.Size.X / 2)
		end
	end
	local b = CarSignals.blink()
	CarSignals.turn(b, m, 1, true, 0)
	local seen = 0
	for _, p in m:GetDescendants() do
		if p.Name == "TurnSignal" then
			seen += 1
			local q = p.CFrame.Position
			if q.X >= 0 or math.abs(q.X) > wide or p.Transparency ~= 0 or math.min(math.abs(q.Z - lo), math.abs(q.Z - hi)) > (if wide < 3 then 2.5 else 1.2) then
				table.insert(off, `{id} {q}`)
			end
		end
	end
	count += 1
	if seen ~= 2 then
		table.insert(off, `{id} has {seen}`)
	end
	CarSignals.turn(b, m, 1, true, CarSignals.BLINK * 1.5)
	for _, p in m:GetDescendants() do
		if p.Name == "TurnSignal" and p.Transparency ~= 1 then
			table.insert(off, `{id} doesn't blink`)
		end
	end
	m:Destroy()
end
check(count > 0 and #off == 0, `{count} cars signal at their own lamps {table.concat(off, "; ")}`)
if bad > 0 then
	process.exit(1)
end
