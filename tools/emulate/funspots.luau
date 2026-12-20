--!nocheck
-- Checks that no meadow fun spot (shared/MeadowLand.SPOTS) lies under or in anything the server
-- builds in the shared world (server/World with its hub, stunt park, car park, signposts...):
-- every part standing over a spot's ground (with a margin) is listed.
--
--   lune run tools/emulate/funspots.luau build/place.rbxl
local process = require("@lune/process")
local Emu = require("./roblox")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local M = emu.require(RS.Shared.MeadowLand)
TownView.sharedGround = true
World.build(game.Workspace, TownView.MEADOW, nil, TownView.GRASS)
pcall(function()
	emu.require(SSS.Server.Signposts).build(game.Workspace.World)
end)
local SKIP = { Meadow = true, Base = true, Edge = true }
local boxes = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and not SKIP[d.Name] then
		local cf, s = d.CFrame, d.Size
		local hx = (math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z) / 2
		local hy = (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) / 2
		local hz = (math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z) / 2
		local p = cf.Position
		-- (Only things standing up off the ground: roads, kerbs and pads lie flat.)
		if p.Y + hy > M.MEADOW_TOP + 1.5 and math.max(hx, hz) < 1500 then
			table.insert(boxes, { p.X - hx, p.X + hx, p.Z - hz, p.Z + hz, d:GetFullName() })
		end
	end
end
local bad = 0
for _, s in M.SPOTS do
	local hits = {}
	for _, b in boxes do
		-- Sample the spot's ground (as its footprint) against the box.
		local step = 4
		local function inBox(x, z)
			return x > b[1] - 6 and x < b[2] + 6 and z > b[3] - 6 and z < b[4] + 6
		end
		local hit = false
		if s.kind == "hill" then
			local H = M.HILL
			for a = H.BACK, H.RUN, step do
				for c = -H.FOOT, H.FOOT, step do
					if inBox(s.x + s.fx * a - s.fz * c, s.z + s.fz * a + s.fx * c) then
						hit = true
					end
				end
			end
		else
			local R = (if s.kind == "pond" then M.POND_R else M.FIRE_R) + 8
			for x = -R, R, step do
				for z = -R, R, step do
					if x * x + z * z <= R * R and inBox(s.x + x, s.z + z) then
						hit = true
					end
				end
			end
		end
		if hit then
			table.insert(hits, b[5])
		end
	end
	if #hits > 0 then
		bad += 1
		print(`{s.kind} {s.i} at {math.floor(s.x)},{math.floor(s.z)}: {#hits} parts, e.g. {hits[1]}`)
	end
end
print(`{#M.SPOTS} spots, {#boxes} standing parts, {bad} spots touching something`)
