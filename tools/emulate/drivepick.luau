--!nocheck
-- DRIVE takes the car the garage shows (client/GetIn.driveUid, client/Cars): your race car until
-- you pick another in the garage, then that one; a car you don't own never counts.
--
--   lune run tools/emulate/drivepick.luau build/place.rbxl

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance = roblox.Instance

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")

local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players

local store = emu.require(RS.Shared.Game.store)
local function car(uid, model)
	return { uid = uid, model = model, color = "#ff0000", upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } }
end
store.useGame.setState({ cars = { car("a", "hatch"), car("b", "hatch"), car("c", "hatch") }, raceCar = "b", selectedCar = nil })

local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local GetIn = emu.require(Client.GetIn)

assert(GetIn.driveUid() == "b", `no pick: the race car, got {GetIn.driveUid()}`)
GetIn.choose("c")
assert(GetIn.driveUid() == "c", `picked c in the garage, got {GetIn.driveUid()}`)
GetIn.choose("nope")
assert(GetIn.driveUid() == "c", "a car you don't own is ignored")
store.useGame.setState({ cars = { car("a", "hatch"), car("b", "hatch") } })
assert(GetIn.driveUid() == "b", "the picked car sold: back to the race car")
store.useGame.setState({ cars = { car("a", "hatch") }, raceCar = nil })
assert(GetIn.driveUid() == "a", "no race car: the best car")
print("drivepick: DRIVE takes the garage's pick, else the race car")
