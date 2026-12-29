--!nocheck
-- Checks that a scene's fog (DayNight.setRaceFog: a race, Rusty's lot, the Daily Spin's dark room)
-- never outlives its scene: the town's light comes back once the scene's owner is gone, even if
-- the scene never called endRaceFog (2026-12-18: the Daily Spin's room fog, ending at 300 studs,
-- was found over Velora's streets at night). Runs by day and by night.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/racefog.luau build/place.rbxl

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Color3 = roblox.Instance, roblox.Color3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local me = Instance.new("Player")
me.Name = "You"
me.Parent = game:GetService("Players")
game:GetService("Players").LocalPlayer = me
local Js = emu.require(RS.Shared.Game.__js)
local clock = emu.require(RS.Shared.Game.clock)
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local DayNight = emu.require(client.DayNight)

local function at(night: boolean): number
	local t = 1760000000000
	while not (clock.isNight(t) == night and (not night or clock.nightAmount(clock.dayPhase(t)) > 0.95)) do
		t += 10000
	end
	return t
end

local function look(): string
	local air = Lighting:FindFirstChild("Air")
	return `FogEnd {Lighting.FogEnd}, FogColor #{Lighting.FogColor:ToHex()}, Brightness {string.format("%.2f", Lighting.Brightness)}, Air {if air then "in" else "out"}`
end

local failed = 0
local function check(name: string, ok: boolean)
	print(`  {if ok then "ok  " else "FAIL"} {name}: {look()}`)
	if not ok then
		failed += 1
	end
end

for _, night in { false, true } do
	local now = at(night)
	Js.setClock(function()
		return now
	end)
	print(if night then "Night" else "Day")
	DayNight.raceFog = nil
	DayNight.apply(now)
	local town = Lighting.FogEnd
	check("town streets", town == 100000 and Lighting:FindFirstChild("Air") ~= nil)

	-- The Daily Spin's room, owned by its panel.
	local gui = Instance.new("ScreenGui")
	gui.Parent = game:GetService("StarterGui")
	local panel = Instance.new("Frame")
	panel.Parent = gui
	DayNight.setRaceFog({ color = Color3.fromHex("#0b1730"), near = 130, far = 300, room = { ambient = Color3.fromHex("#a4a2c0") }, owner = panel })
	check("Daily Spin open", Lighting.FogEnd == 300 and Lighting:FindFirstChild("Air") == nil)
	-- Its screen goes without its close running (no endRaceFog).
	panel:Destroy()
	DayNight.apply(now)
	check("Daily Spin gone, never ended its fog", Lighting.FogEnd == 100000 and Lighting:FindFirstChild("Air") ~= nil and DayNight.raceFog == nil)

	-- A race whose cars folder is taken out of the world.
	local cars = Instance.new("Folder")
	cars.Parent = game:GetService("Workspace")
	DayNight.setRaceFog({ color = Color3.fromHex("#cfe3f5"), near = 350, far = 1312, owner = cars })
	check("race running", Lighting.FogEnd == 1312)
	DayNight.apply(now)
	check("race still running next frame", Lighting.FogEnd == 1312)
	cars.Parent = nil
	DayNight.apply(now)
	check("race folder gone", Lighting.FogEnd == 100000 and DayNight.raceFog == nil)

	-- The normal way out still works.
	local lot = Instance.new("Model")
	lot.Parent = game:GetService("Workspace")
	local fog = { color = Color3.fromHex("#9fd0ff"), near = 380, far = 1200, owner = lot }
	DayNight.setRaceFog(fog)
	DayNight.endRaceFog(fog)
	check("scene closed normally", Lighting.FogEnd == 100000)
end

print(if failed == 0 then "all ok" else `{failed} failed`)
process.exit(if failed == 0 then 0 else 1)
