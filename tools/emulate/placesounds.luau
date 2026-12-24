--!nocheck
-- Walks a listener through the places client/PlaceSounds plays (a Meridian street, Highvale, the
-- Raceway with and without a Grand Prix on, a farmstead, a sewer registered as a place, the Hub)
-- and prints each bed's Sound.Volume and every call it makes, so the mix can be checked without
-- Studio: nothing should play at the Hub, the city's beds only in the city, the sewer shuts the
-- outdoors out.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/placesounds.luau build/place.rbxl

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

-- Heartbeat that keeps its callbacks, so the frames can be stepped here.
local beats = {}
roblox.implementProperty("RunService", "Heartbeat", function()
	return {
		Connect = function(_, fn)
			table.insert(beats, fn)
			return { Disconnect = function() end, Connected = true }
		end,
	}
end)

-- (Before ./roblox, which gives every signal a Connect that drops its callback.)
local Emu = require("./roblox")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Metro = emu.require(RS.Shared.Metro)
local Landscape = emu.require(RS.Shared.Landscape)
local Raceway = emu.require(RS.Shared.Raceway)
local Mixer = emu.require(Client.Sounds.Mixer)

-- Sounds that remember their volume and what played.
local made = {}
local played = {}
Mixer.sound = function(id, _group, name)
	local s = { Name = name, Volume = 0, TimeLength = 40, TimePosition = 0, IsLoaded = true, IsPlaying = false, IsPaused = false, Looped = false, PlaybackSpeed = 1 }
	function s:Play()
		self.IsPlaying, self.IsPaused = true, false
		if not string.find(name, "#", 1, true) then
			table.insert(played, name)
		end
	end
	function s:Pause()
		self.IsPlaying, self.IsPaused = false, true
	end
	function s:Resume()
		self.IsPlaying, self.IsPaused = true, false
	end
	function s:Stop()
		self.IsPlaying = false
	end
	function s:Destroy() end
	made[name] = s
	return s
end

local PlaceSounds = emu.require(Client.PlaceSounds)
PlaceSounds.start()
local cam = game.Workspace.CurrentCamera
local sewerOn = false
PlaceSounds.place("sewer", function()
	return if sewerOn then 1 else 0
end)

local function at(label, x, y, z, seconds, race)
	cam.CFrame = CFrame.new(x, y, z)
	game.Workspace:SetAttribute("HubEvent", if race then '{"id":"race","phase":"live","heat":{}}' else nil)
	played = {}
	for _ = 1, math.floor(seconds * 30) do
		for _, fn in beats do
			fn(1 / 30)
		end
	end
	local line = {}
	for name, s in made do
		if string.find(name, "#", 1, true) and s.IsPlaying and s.Volume > 0.001 then
			table.insert(line, `{name}={string.format("%.2f", s.Volume)}`)
		end
	end
	table.sort(line)
	print(`{label}:\n  beds  {table.concat(line, "  ")}\n  calls {table.concat(played, ", ")}`)
end

at("Hub", 0, 10, 0, 20)
local mx, mz = Metro.toWorld(Metro.U_LINES[3] + 30, Metro.V_LINES[3] + 30)
at("Meridian street", mx, Metro.Y + 5, mz, 40)
local hl = Landscape.CITY_LINES
at("Highvale", hl[2] + 30, Landscape.CITY_Y + 5, hl[2] + 30, 20)
local rx, rz = Raceway.toWorld(Raceway.at(0))
at("Raceway, no race", rx, 5, rz, 20)
at("Raceway, Grand Prix on", rx, 5, rz, 40, true)
local f = Landscape.FARMS[1]
at(`Farmstead ({f.kind})`, f.x + 20, f.y + 5, f.z, 60)
sewerOn = true
at("Sewer (registered place) under Meridian", mx, Metro.Y - 60, mz, 30)
sewerOn = false
-- Mango Key (as client/IslandLife registers it, on the player's OnIsland).
local islandOn = false
PlaceSounds.place("island", function()
	return if islandOn then 1 else 0
end)
islandOn = true
at("Mango Key", 0, 10, 0, 240)
islandOn = false
at("Back to the Hub", 0, 10, 0, 20)
