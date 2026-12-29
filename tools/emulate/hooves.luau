--!nocheck
-- How far a grazing animal's hooves slide while they're on the ground, and how far it's drawn from the
-- way it's going, over an hour or so of its day (client/AnimalMeshes.roam).
--
--   lune run tools/emulate/hooves.luau build/place.rbxl
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local emu = Emu.load(process.args[1])
local game = emu.game
local A = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.AnimalMeshes)
local Shapes = emu.require(game:GetService("ReplicatedStorage").Shared.AnimalShapes)
emu.require(game:GetService("ReplicatedStorage").Shared.Models.Builder).previewMeshes = true
local DT = 1 / 60
for _, kind in { "cow", "horse", "sheep", "stag", "doe", "pig" } do
	local j = Shapes[kind].joints
	local jump, prev = 0, {}
	local a = { kind = if kind == "stag" or kind == "doe" then "deer" else kind, x = 0, y = 0, z = 0, r = 14, speed = 0.1, phase = 1.3 }
	local last, slide, ground, worst, moving, going, stopSlide, stopMost = {}, 0, 0, 0, 0, 0, 0, 0
	local lastAt, lastWalk, run = nil, 0, {}
	for f = 0, 40 * 60 do
		local at, s = A.roam(a, kind, 100 + f * DT)
		local bones = A.bones(kind, 1, s)
		local stopping = (s.walk > 0 and s.walk < 0.98) or (s.square or 0) > 0 and s.square < 1
		local v = lastAt and (at.Position - lastAt.Position).Magnitude / DT or 0
		for _, n in { "f2-", "f2+", "h2-", "h2+" } do
			local top = if n:sub(1, 1) == "f" then j.fore else j.hind
			local p = (at * bones[n]) * Vector3.new(top[1] * (if n:sub(3) == "-" then -1 else 1), 0, top[3])
			local q = last[n]
			if q and p.Y < 0.02 and q.Y < 0.02 then
				local d = Vector3.new(p.X - q.X, 0, p.Z - q.Z).Magnitude
				if v > 0.02 then
					if not stopping then
						slide += d; ground += DT
					end
				end
				if stopping then
					stopSlide += d; stopMost = math.max(stopMost, d / DT)
				end
				if not stopping then worst = math.max(worst, d / DT) end
			end
			if q then
				jump = math.max(jump, (p - q).Magnitude / DT)
			end
			last[n] = p
		end
		lastAt = at
	end
	print(string.format("%-6s walking: %.2f studs/s slid (most %.2f); setting off and stopping: %.2f studs in all, most %.2f studs/s; fastest hoof %.1f", kind, slide / math.max(ground, DT), worst, stopSlide, stopMost, jump))
end

-- A dog that trots along, stops and sets off again: how far its paws slide on the ground.
local Dogs = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.Dogs)
local folder = roblox.Instance.new("Folder")
folder.Parent = game.Workspace
for _, breed in { "retriever", "husky", "corgi", "beagle", "dachshund" } do
	local dog = Dogs.new(folder, breed, 1, "#cc3333", 1, 3)
	local x, v, last, low, slid, most = 0, 0, {}, {}, 0, 0
	for f = 0, 60 * 6 do
		local t = f * DT
		v += (((t < 2 or t > 4.5) and 6 or 0) - v) * DT * 6 -- (client/TownLife.walkDog trails its walker so)
		x += v * DT
		local list, cfs = {}, {}
		Dogs.pose(dog, roblox.CFrame.new(0, 0, x), 100 + t, nil, nil, list, cfs)
		for i, b in dog.near do
			if b.bone:sub(2, 2) == "p" then
				-- (A paw is down when it's as low as it goes. Its bits are counted each.)
				local p, q = cfs[i].Position, last[i]
				if q and t > 1.9 and t < 4.4 and p.Y - (low[i] or p.Y) < 0.008 and v < 3 then
					local d = Vector3.new(p.X - q.X, 0, p.Z - q.Z).Magnitude
					slid += d
					most = math.max(most, d / DT)
				end
				low[i] = math.min(low[i] or p.Y, p.Y)
				last[i] = p
			end
		end
	end
	print(string.format("%-10s stopping: %.2f studs slid, most %.2f studs/s", breed, slid, most))
end
