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
local function lit(m)
	local heads, tails = lampsOf(m)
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
if bad > 0 then
	process.exit(1)
end
