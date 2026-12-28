--!nocheck
-- Runs the racing soundtrack (client/Sounds/Race) with the town's music, a place's own tune and Rave
-- Mode's through every kind of race: starting, finishing, leaving, a restart, the Music switch, and
-- a song that won't load, and fails if anything else musical plays with it, or the town's music
-- doesn't come back.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/racemusic.luau build/place.rbxl

local process = require("@lune/process")
local roblox = require("@lune/roblox")

local beats = {}
roblox.implementProperty("RunService", "Heartbeat", function()
	return {
		Connect = function(_, fn)
			table.insert(beats, fn)
			return { Disconnect = function() end, Connected = true }
		end,
	}
end)
local Emu = require("./roblox")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Rules = emu.require(RS.Shared.RaceMusic)
for k, list in { emu.require(RS.Shared.AudioAssets).race, emu.require(RS.Shared.AudioAssets).music } do
	for _, e in list do
		e.id = if e.id == 0 then k else e.id
	end
end
local Mixer = emu.require(Client.Sounds.Mixer)
local live = {}
Mixer.sound = function(_id, _group, name)
	local s = { Name = name, Volume = 0, TimePosition = 0, TimeLength = 40, IsLoaded = true, IsPlaying = false }
	s.Ended = { Connect = function(_, fn)
		s.done = fn
	end }
	function s:Play()
		self.IsPlaying = true
	end
	s.Resume = s.Play
	function s:Pause()
		self.IsPlaying = false
	end
	function s:Destroy()
		self.IsPlaying = false
		live[self] = nil
	end
	live[s] = true
	return s
end
local Music = emu.require(Client.Sounds.Music)
local Race = emu.require(Client.Sounds.Race)
local Rave = emu.require(Client.Sounds.Rave)
local RaceLock = emu.require(Client.RaceLock)
local PlaceSounds = emu.require(Client.PlaceSounds)
Music.start()
Race.start()
Rave.listen()
PlaceSounds.start()

-- (The game's own clock runs on with the frames.)
local function run(seconds)
	for _ = 1, seconds * 30 do
		for _, fn in beats do
			fn(1 / 30)
		end
	end
end
local function heard()
	local race, other = nil, {}
	for s in live do
		if s.IsPlaying and s.Volume > 0.01 then
			if string.find(s.Name, "^Race ") then
				race = s
			elseif not string.find(s.Name, "^Place ") or string.find(s.Name, "Maui") then
				-- (Gulls and waves aren't music: they carry on.)
				table.insert(other, s.Name)
			end
		end
	end
	return race, other
end
local function racing(what)
	local race, other = heard()
	assert(race and math.abs(race.Volume - Rules.TRIM) < 0.02, `{what}: no racing song`)
	assert(#other == 0, `{what}: also heard {table.concat(other, ", ")}`)
	return race.Name
end
local function town(what)
	local race, other = heard()
	assert(not race, `{what}: the racing song is still on`)
	assert(#other == 1, `{what}: town music heard {#other} times`)
end

run(6)
town("before")
for key in Rules.RACES do
	local set = if key == "drag" or key == "kart" then function(on)
		Mixer.hold("camera", on)
		Race.set(key, on)
	end else function(on)
		RaceLock.set(key, if on then function() end else nil)
	end
	set(true)
	run(5)
	local first = racing(key)
	set(false)
	run(8)
	town(`{key} over`)
	set(true)
	run(3)
	assert(racing(`{key} again`) == first, "picks the song up where it was")
	set(false)
	run(135)
	town(`{key} long over`)
	print(`{key}: {first}, then the town's music back`)
end
-- Somewhere with a tune and a sound of its own (Mango Key): the racing song still plays, alone.
local on = true
PlaceSounds.place("island", function()
	return if on then 1 else 0
end)
game.Workspace.CurrentCamera.CFrame = roblox.CFrame.new(0, 10, 0)
run(6)
do
	local race, other = heard()
	assert(not race and #other == 1 and string.find(other[1], "Maui"), "the island's own tune")
end
RaceLock.set("trial", function() end)
run(3)
racing("in a place with its own music")
-- Rave Mode comes on during a race: heard only after it.
Rave.start()
run(6)
racing("rave on")
Rave.stop()
-- The song ends mid-race: another one follows.
local before = Race.nowPlaying()
for s in live do
	if s.Name == `Race {before}` then
		s.done()
	end
end
run(5)
racing("next song")
assert(Race.nowPlaying() ~= before, "a different song next")
-- One that won't load is given up on.
before = Race.nowPlaying()
for s in live do
	if s.Name == `Race {before}` then
		s.IsLoaded = false
	end
end
local clock0 = os.clock()
while os.clock() - clock0 < Rules.LOAD + 0.5 do
	run(1)
end
run(5)
racing("after one that won't load")
assert(Race.nowPlaying() ~= before, "moved on from the song that won't load")
-- The Music switch and the Sound switch, mid-race.
Mixer.set({ music = { on = false } })
run(5)
assert(not heard(), "music off")
Mixer.set({ music = { on = true } })
run(5)
racing("music on again")
Mixer.mute(true)
run(5)
assert(not heard(), "muted")
Mixer.mute(false)
run(5)
racing("unmuted")
on = false
RaceLock.set("trial", nil)
run(15)
town("home")
print("racemusic: all good")
