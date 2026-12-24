--!nocheck
-- Runs Mango Key's island life (client/IslandLife: the Coast Road's traffic) for a while with the
-- player on the island and checks it: every vehicle built (game cars, scooters and their riders,
-- the tuk-tuks and the bus with their drivers), each drawn on the Coast Road's asphalt near the
-- camera, none on top of another, all hidden again once the player leaves the island. Then its
-- people and animals: every one built, each person drawn at least once on the way round (and
-- standing where IslandFolk put them), every animal near the road drawn, all hidden on leaving.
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
local Folk = emu.require(RS.Shared.IslandFolk)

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
local folkSeen, beastSeen = {}, {}
local folkNear, beastNear = {}, {} -- the nearest each came to the camera
local foamShown = 0
local function partShown(part)
	return part.CFrame.Position.Y > -1000
end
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
	local folk, beasts = IslandLife._folk()
	local now = os.clock()
	for i, f in folk do
		local fx, fy, fz = Folk.at(f.one, now)
		local d = (Vector3.new(fx, fy, fz) - eye).Magnitude
		folkNear[i] = math.min(folkNear[i] or math.huge, d)
		if f.shown then
			folkSeen[i] = true
			-- Its figure where the person is (within a body length).
			local x, _, z = Folk.at(f.one, os.clock())
			local _ = x
			local far = true
			for _, b in f.fig.bits do
				local at = b.part.CFrame.Position
				if math.abs(at.X - x) < 8 and math.abs(at.Z - z) < 8 then
					far = false
					break
				end
			end
			if far and f.one.kind ~= "walk" and f.one.kind ~= "swim" and f.one.kind ~= "surf" then
				problem(`{f.one.kind} {i} drawn away from where they are`)
			end
		end
	end
	local foams = IslandLife._sea()
	for _, f in foams do
		if f.shown then
			foamShown += 1
			-- On the water's edge (within a wave's run), flat on the sea.
			local at = f.swash[1].CFrame.Position
			if math.abs(at.Y - Island.WATER) > 0.5 then
				problem(`foam at {at} is {at.Y - Island.WATER} studs off the sea`)
			end
			if (Vector3.new(at.X, 0, at.Z) - Vector3.new(f.p.x, 0, f.p.z)).Magnitude > 8 then
				problem(`foam at {at} wandered off its beach's edge`)
			end
		end
	end
	for i, b in beasts do
		local bx, by, bz = Folk.pose(b.a, now, 1)
		beastNear[i] = math.min(beastNear[i] or math.huge, (Vector3.new(bx, by, bz) - eye).Magnitude)
		if b.shown then
			for _, set in b.parts do
				if partShown(set[1]) then
					beastSeen[i] = true
				end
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
local folk, beasts = IslandLife._folk()
print(`{#folk} people, {#beasts} animals`)
if #folk < 30 then
	problem(`only {#folk} people built`)
end
if #beasts < 30 then
	problem(`only {#beasts} animals built`)
end
local fk, missed = {}, 0
for i, f in folk do
	fk[f.one.kind] = (fk[f.one.kind] or 0) + 1
	-- (Ones the camera came well within reach of.)
	if not folkSeen[i] and folkNear[i] < 200 then
		missed += 1
		problem(`{f.one.kind} {i} came {math.floor(folkNear[i])} studs from the camera but was never drawn`)
	end
end
for k, n in fk do
	print(`  {k}: {n}`)
end
local bk, bseen = {}, {}
for i, b in beasts do
	local kk = b.a.look
	bk[kk] = (bk[kk] or 0) + 1
	if beastSeen[i] then
		bseen[kk] = (bseen[kk] or 0) + 1
	elseif beastNear[i] < 100 and b.a.kind ~= "dolphin" and b.a.kind ~= "whale" and b.a.kind ~= "fish" then
		problem(`{kk} {i} came {math.floor(beastNear[i])} studs from the camera but was never drawn`)
	end
end
for k, n in bk do
	print(`  {k}: {n} ({bseen[k] or 0} seen)`)
	if (k == "gull" or k == "turtle" or k == "parrot") and (bseen[k] or 0) == 0 then
		problem(`no {k} ever drawn`)
	end
end
local foams, beams, plume = IslandLife._sea()
print(`{#foams} foam patches ({foamShown} drawn over the lap), {#beams} lighthouse beams`)
if #foams < 100 then
	problem(`only {#foams} foam patches on the beaches`)
end
if foamShown == 0 then
	problem("no foam ever drawn")
end
if #beams ~= 2 then
	problem(`{#beams} lighthouse beams (2 lighthouses)`)
end
if not plume or not plume.Enabled then
	problem("Mount Ember's smoke isn't rising")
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
for i, f in folk do
	for _, b in f.fig.bits do
		if partShown(b.part) then
			problem(`{f.one.kind} {i} still showing after leaving the island`)
			break
		end
	end
end
for i, b in beasts do
	for _, set in b.parts do
		if partShown(set[1]) then
			problem(`{b.a.look} {i} still showing after leaving the island`)
			break
		end
	end
end
for _, f in foams do
	if partShown(f.swash[1]) or partShown(f.out) then
		problem("foam still showing after leaving the island")
		break
	end
end
if plume and plume.Enabled then
	problem("Mount Ember's smoke still rising after leaving the island")
end
for _, b in beams do
	for _, x in b.list do
		if x.Enabled then
			problem("a lighthouse beam still on after leaving the island")
			break
		end
	end
end
if #problems > 0 then
	for _, p in problems do
		print("PROBLEM", p)
	end
	process.exit(1)
end
print("island life: ok")
