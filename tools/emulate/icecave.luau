--!nocheck
-- Builds Frostfall Cavern (shared/IceCave) with the game's own client/IceCave, as a player standing
-- by the frozen falls would see it, and writes its parts and the lights for tools/emulate/render.mjs:
--
--   lune run tools/emulate/icecave.luau build/place.rbxl build/icecave.json [state]
--
-- state is the player's "IceCave" attribute (shared/IceCave encode), e.g. "have=c,v;lit=c;open=0"
-- or "open" for the vault broken. (The mountain's Terrain isn't drawn.) QUEST=n sets the ice cave
-- quest's progress (3: after the keepsakes, 4+: the Deep Freeze open, 99: done: the final chapter's
-- pieces are built from 3 on), KEEPS="101000" the keepsakes taken.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance = roblox.Instance

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Cave = emu.require(RS.Shared.IceCave)

local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Reach", 6300)
world.Parent = game.Workspace
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
local ev = Instance.new("RemoteEvent")
ev.Name = "IceCave"
ev.Parent = remotes
remotes.Parent = RS

local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
local state = process.args[3] or ""
if state == "open" then
	player:SetAttribute("IceVault", true)
	state = "have=c,v,p,g;lit=c,p,v,g;open=1"
end
player:SetAttribute("IceCave", state)
if process.env.QUEST then
	player:SetAttribute("SideQuests", `icecave={process.env.QUEST}`)
end
if process.env.KEEPS then
	player:SetAttribute("IceKeeps", process.env.KEEPS)
end

local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local IceCave = emu.require(Client.IceCave)
IceCave.start()
for _ = 1, 5 do
	Emu.resumeWaits()
end
assert(IceCave.build, "client/IceCave never got going")
local co = coroutine.create(IceCave.build)
local ok, err = coroutine.resume(co)
if not ok then print("build error:", err) end
for _ = 1, 80 do
	Emu.resumeWaits()
end

local parts, lights, prompts = {}, {}, 0
local model = game.Workspace:FindFirstChild("FrostfallCavern")
assert(model, "no cave built")
-- FISH=pool|wide|sign: Frostfall Pool's fishing holes (shared/FishingDeck) on the Frozen Lake too,
-- and a camera on them.
local camera = nil
if process.env.FISH then
	local Deck = emu.require(RS.Shared.FishingDeck)
	local Rules = emu.require(RS.Shared.Fishing)
	local fm = Deck.buildFrostfall(model)
	assert(fm, "no Frostfall Pool built")
	local mk = Rules.spot("frostfall").marks[2]
	local f = roblox.CFrame.new(mk.x, mk.y, mk.z) * roblox.CFrame.Angles(0, mk.yaw, 0)
	local S = Rules.FROSTFALL_SIGN
	local sf = roblox.CFrame.new(S.x, S.y, S.z) * roblox.CFrame.Angles(0, S.yaw, 0)
	local from, at
	if process.env.FISH == "wide" then
		from, at = (f * roblox.CFrame.new(-6, 16, 26)).Position, (f * roblox.CFrame.new(4, 0, -6)).Position
	elseif process.env.FISH == "sign" then
		from, at = (sf * roblox.CFrame.new(2, 5, -16)).Position, (sf * roblox.CFrame.new(0, 4, 0)).Position
	else
		-- Over the shoulder as when fishing (client/Fishing cameraFor).
		from, at = (f * roblox.CFrame.new(3, 7.5, 7)).Position, (f * roblox.CFrame.new(0, -2.5, -Rules.HOLE_FROST)).Position
	end
	camera = { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = 60 }
end
for _, d in model:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		table.insert(parts, Gui.partOf(d))
	end
	if d:IsA("PointLight") then
		local p = d.Parent.CFrame.Position
		table.insert(lights, { at = { p.X, p.Y, p.Z }, color = d.Color:ToHex(), range = d.Range, brightness = d.Brightness })
	end
	if d:IsA("ProximityPrompt") then
		prompts += 1
	end
end
print(`{#parts} parts, {#lights} lights, {prompts} prompts, frozen car: {model:FindFirstChildWhichIsA("Model") ~= nil}`)
fs.writeFile(process.args[2] or "build/icecave.json", serde.encode("json", { parts = parts, lights = lights, camera = camera, room = { ambient = "4d6f92" }, fog = { color = "0b2236", start = 80, ["end"] = 320 } }))
