--!nocheck
-- Runs client/SpeedWake behind a car in the emulator: it starts at speed, keeps its season's bits and
-- road dust, turns off in the wet, under a roof, off the ground, indoors and with Reduce Motion on, and
-- leaves nothing behind.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/speedwake.luau build/place.rbxl

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Enum = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Enum
local ground, roof = nil, false
roblox.implementMethod("Workspace", "Raycast", function(_, _, dir)
	if dir.Y > 0 then
		return if roof then { Instance = ground, Material = Enum.Material.Concrete, Position = Vector3.zero } else nil
	end
	return if ground then { Instance = ground, Material = ground.Material, Position = Vector3.zero } else nil
end)
local Emu = require("./roblox")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local me = Instance.new("Player")
me.Parent = game:GetService("Players")
game:GetService("Players").LocalPlayer = me
local Images = emu.require(game:GetService("ReplicatedStorage").Shared.Models.SkyImages)
local DayNight, TownWeather = emu.require(client.DayNight), emu.require(client.TownWeather)
local Wake = emu.require(client.SpeedWake)
local road = Instance.new("Part")
road.Material = Enum.Material.Asphalt
ground = road

local now = 0
os = setmetatable({ clock = function() return now end }, { __index = os })
local function streams()
	local rate, dust, n = 0, 0, 0
	for _, p in game.Workspace:GetChildren() do
		if p.Name == "SpeedWake" and p:GetAttribute("Old") == nil then
			for _, e in p:GetChildren() do
				n += 1
				if e.Name == "RoadDust" then dust += e.Rate else rate += e.Rate end
			end
		end
	end
	return rate, dust, n
end
local character = Instance.new("Model")
-- (A key a case: each starts clean, and its looks aren't waited for.)
local case = 0
local function go(speed, frames)
	for _, p in game.Workspace:GetChildren() do
		if p.Name == "SpeedWake" then p:SetAttribute("Old", true) end
	end
	case += 1
	for i = 1, frames or 30 do
		Wake.other(`case{case}`, CFrame.new(0, 3, -i), Vector3.new(0, 0, -speed), 40, 1 / 60, character)
	end
	return streams()
end
local function check(what, ok)
	assert(ok, "speedwake: " .. what)
	print("  ok  " .. what)
end
local _, _, n = go(100)
check("waits for its pictures", n == 0)
for _, id in Images.fliers do
	game.Workspace:SetAttribute(`Sky{id}`, `rbxassetid://{id}`)
end
check("nothing at a town pace", select(3, go(30)) == 0)
local bits, dust = go(100)
check(`bits ({bits}) and dust ({dust}) a second at speed`, bits > 10 and bits < 55 and dust > 20 and dust < 60)
local slow = go(60)
check(`fewer going slower ({slow})`, slow > 0 and slow < bits * 0.6)
for _, p in game.Workspace:GetChildren() do
	if p.Name == "SpeedWake" then
		assert(p.CFrame.Position.Y > 0.3 and p.CFrame.Position.Y < 5 and math.abs(p.CFrame.Position.X) < 4, `out of place: {p.CFrame.Position}`)
	end
end
roof = true
check("nothing in a tunnel", go(100) == 0)
roof = false
ground = nil
check("nothing in the air", go(100) == 0)
ground = game.Workspace.Terrain
local b, d = go(100)
check("bits but no road dust off the road", b > 10 and d == 0)
ground = road
TownWeather.last = { weather = { rain = 0.6, wet = 1, snow = 0 } }
b, d = go(100)
check("nothing in the wet", b == 0 and d == 0)
TownWeather.last = nil
DayNight.desert = true
b, d = go(100)
check("only sand in the desert", b == 0 and d > 10)
DayNight.desert = false
DayNight.indoor = {}
check("nothing indoors", select(3, go(100)) == 0)
DayNight.indoor = nil
me:SetAttribute("ReduceMotion", true)
check("nothing with Reduce motion", select(3, go(100)) == 0)
