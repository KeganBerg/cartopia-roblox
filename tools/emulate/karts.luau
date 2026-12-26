--!nocheck
-- The three kart circuits (client/KartWorld) as a race draws them, for tools/emulate/render.mjs:
--
--   lune run tools/emulate/karts.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/kart-<main|docks|canyon>-<view>.json out.png - "$(cat build/kart-<id>-<view>-cam.json)"
--
-- grid: behind the start line; a, b, c: a quarter, half and three quarters of the way round, from
-- just behind a kart; stand: a grandstand; over: the whole circuit.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Builder = emu.require(RS.Shared.Models.Builder)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
pcall(Builder.useLibrary, 1)
local KartWorld = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.KartWorld)
local K = emu.require(RS.Shared.Game.kart)
local Gui = require("./gui")
local S = KartWorld.S

-- The server's model library (server/init), which the town circuit's shops and trees come from.
do
	local library = roblox.Instance.new("Folder")
	library.Name = "ModelLibrary"
	local buildings = roblox.Instance.new("Folder")
	buildings.Name = "Buildings"
	buildings.Parent = library
	library.Parent = RS
	for _, def in emu.require(RS.Shared.Game.data).BUILDINGS do
		local name = Builder.buildingName(def.id, 1)
		local m = name and Builder.build(name)
		if m then
			m.Name = def.id
			m.Parent = buildings
		end
	end
	for _, id in { "tree", "pine", "bush" } do
		print(id, if buildings:FindFirstChild(id) then "in the library" else "MISSING")
	end
end

for _, def in K.TRACKS do
	if process.env.TRACK and process.env.TRACK ~= def.id then
		continue
	end
	local t = K.buildTrack(def)
	local world = KartWorld.circuit(t)
	local function dump(name)
		local parts = {}
		for _, d in world:GetDescendants() do
			if d:IsA("BasePart") and (d.Transparency < 1 or d.Name == "Fans") then
				table.insert(parts, Gui.partOf(d))
			end
		end
		fs.writeFile(`build/kart-{def.id}-{name}.json`, serde.encode("json", { parts = parts }))
		print(`{def.id} {name}: {#parts} parts`)
	end
	local n = t.n
	local function cam(name, from, at, fov)
		local o = KartWorld.ORIGIN
		fs.writeFile(`build/kart-{def.id}-{name}-cam.json`, serde.encode("json", { from = { o.X + from[1] * S, from[2] * S, o.Z + from[3] * S }, at = { o.X + at[1] * S, at[2] * S, o.Z + at[3] * S }, fov = fov, far = 6000 }))
		dump(name)
	end
	local function behind(name, k)
		k %= n
		local q = (k + math.max(1, math.floor(n / 60))) % n
		local x, z = t.x[k], t.z[k]
		local dx, dz = t.x[q] - x, t.z[q] - z
		local l = math.sqrt(dx * dx + dz * dz)
		dx, dz = dx / l, dz / l
		-- (The race's own camera: client/KartRun.)
		KartWorld.detail(KartWorld.ORIGIN + roblox.Vector3.new(x * S, 0, z * S))
		cam(name, { x - dx * 6, 3, z - dz * 6 }, { x + dx * 4, 0.55, z + dz * 4 }, 58)
	end
	behind("grid", n - math.floor(n / 80))
	behind("a", n // 4)
	behind("b", n // 2)
	behind("c", n * 3 // 4)
	-- The grandstand's crowd and, by the first stack or shop, the trackside up close.
	for _, d in world:GetDescendants() do
		if d.Name == "Fans" then
			local at = d.CFrame.Position
			local out = d.CFrame.LookVector * -1
			local o = KartWorld.ORIGIN
			local from = (at + out * 45 + roblox.Vector3.new(0, 12, 0) - o) / S
			local to = (at - o) / S
			cam("stand", { from.X, from.Y, from.Z }, { to.X, to.Y + 0.4, to.Z }, 55)
			break
		end
	end
	cam("over", { 0, 90, 90 }, { 0, 0, 0 }, 60)
end
