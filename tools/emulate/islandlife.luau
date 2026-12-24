--!nocheck
-- Runs Mango Key's island life (client/IslandLife: the Coast Road's traffic) for a while with the
-- player on the island and checks it: every vehicle built (game cars, scooters and their riders,
-- the tuk-tuks and the bus with their drivers), each drawn on the Coast Road's asphalt near the
-- camera, none on top of another, all hidden again once the player leaves the island.
--
--   lune run tools/emulate/islandlife.luau build/place.rbxl [seconds]

local fs = require("@lune/fs")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3 = roblox.Instance, roblox.Vector3

local place = process.args[1] or "build/place.rbxl"
local SECONDS = tonumber(process.args[2] or "60")
local _ = fs

local emu = Emu.load(place)
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Builder = emu.require(RS.Shared.Models.Builder)
local Island = emu.require(RS.Shared.Island)
local Traffic = emu.require(RS.Shared.IslandTraffic)

local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player

Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
local IslandLife = emu.require(Client.IslandLife)
local step = IslandLife.attach()

local problems = {}
local function problem(msg)
	if #problems < 25 then
		table.insert(problems, msg)
	end
end

player:SetAttribute("OnIsland", true)
-- The camera rides along the Coast Road a little above it, round the island in the time given.
local dt = 1 / 15
local steps = math.floor(SECONDS / dt)
local seen = {}
for k = 1, steps do
	local s = k / steps * Island.ROAD_LENGTH
	local x, z, y = Island.alongRoad(s, -30)
	local eye = Vector3.new(x, y + 20, z)
	step(dt, eye)
	for i, r in IslandLife._rides() do
		local at
		if r.model then
			at = r.model:GetPivot().Position
		elseif r.parts then
			at = r.parts[1].CFrame.Position
		end
		if r.shown then
			seen[i] = true
			local d, _, _, top = Island.road(at.X, at.Z, 40)
			if not d or d > Island.ROAD_HALF - 1 then
				problem(`{r.car.kind.kind} {i} drawn off the road at {at}`)
			elseif math.abs(at.Y - top) > 3 then
				problem(`{r.car.kind.kind} {i} drawn {at.Y - top} studs off the road's top`)
			end
		end
	end
end
local rides = IslandLife._rides()
print(`{#rides} vehicles`)
local kinds = {}
for i, r in rides do
	kinds[r.car.kind.kind] = (kinds[r.car.kind.kind] or 0) + 1
	if not seen[i] then
		problem(`{r.car.kind.kind} {i} was never drawn on the way round`)
	end
	if (r.car.kind.kind == "tuktuk" or r.car.kind.kind == "bus" or r.car.kind.kind == "scooter") and not r.fig then
		problem(`{r.car.kind.kind} {i} has nobody driving it`)
	end
end
for k, n in kinds do
	print(`  {k}: {n}`)
end
if #rides < #Traffic.fleet(false) then
	problem(`only {#rides} of {#Traffic.fleet(false)} vehicles were built`)
end
-- Off the island: everything goes out of sight.
player:SetAttribute("OnIsland", nil)
step(dt, Vector3.new(0, 50, 0))
for i, r in rides do
	local at = if r.model then r.model:GetPivot().Position else r.parts[1].CFrame.Position
	if at.Y > -1000 then
		problem(`{r.car.kind.kind} {i} still showing after leaving the island`)
	end
end
if #problems > 0 then
	for _, p in problems do
		print("PROBLEM", p)
	end
	process.exit(1)
end
print("island life: ok")
