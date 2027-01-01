--!strict
-- The sounds of the world's newer places (recordings and rules in shared/PlaceSounds):
--   - Velora City and Downtown Highvale: traffic by day, the city's hum by night, people talking
--     on the sidewalks, a horn now and then from a city car near you; a shop's door bell as you
--     walk in (client/Interiors), and the lift's doors at your floor (client/Lifts);
--   - the Cartopia Raceway: the crowd in the stands, which swells and cheers while a Grand Prix
--     is on, and race cars screaming round the lap;
--   - the farmland: the farmsteads' yards heard as you pass (a dog, a rooster far off), and the
--     animals, each from where it stands (cows and sheep in their fields from client/Farmland, the
--     pigs in the yards' pens);
--   - places under or inside the world, which their own modules register with PlaceSounds.place:
--     the sewers under Velora (water, drips, rats), the ice cave (wind, cracking ice), and Mango
--     Key out at sea (waves, gulls, a far-off steel drum, its own island tune). While
--     you're in one, the outdoor sounds (the town's beds and birds, the city) fade away
--     (PlaceSounds.cover, read by Sounds/Ambience).
--
-- All of it is in the Town group (the Menu's Town sounds switch and slider), quiet while another
-- screen has the camera (Mixer.hold) and under the Sound switch, like the town's own beds. Beds are
-- one looping Sound each, paused whenever they're out of earshot; calls are short Sounds placed
-- in the world where they come from, gone once they've played.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local P = require(Shared:WaitForChild("PlaceSounds")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local FarmProps = require(Shared:WaitForChild("FarmProps")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local Mixer = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Mixer")) :: any

local PlaceSounds = {}

type Place = { name: string, at: (Vector3) -> number, bed: string?, music: string?, open: boolean?, calls: { string } }
local places: { [string]: Place } = {}
local shares: { [string]: number } = {} -- each registered place's share of you, last frame
local cover = 0
local hushed = 0 -- how far the game's own music gives way (an open place leaves the outdoors be)
local level = 0
local tuneLevel = 0
local rng = Random.new()

-- Registers a place under or inside the world: at(p) says how far you're in it (0..1) at p; its
-- bed (a key of PlaceSounds.BEDS) and calls (keys of PlaceSounds.CALLS) play while you are, and
-- the outdoor sounds fade by the same share. Presets: "sewer", "iceCave", and the Catacombs'
-- "catacombs", "crypts", "dungeons", "inferno".
--   PlaceSounds.place("sewer", function(p) return if inSewer(p) then 1 else 0 end)
local PRESETS = {
	sewer = { bed = "sewer", music = "sewerMusic", calls = { "drip", "rat" } },
	iceCave = { bed = "iceCave", music = "iceCaveMusic", calls = { "ice", "drip" } },
	-- Under Snowcrest Peaks, the Comet Vault's rooms (client/Vale): Steamvale's cave, and the ice.
	valeSteam = { bed = "sewer", music = "iceCaveMusic", calls = { "drip" } },
	valeIce = { bed = "iceCave", music = "iceCaveMusic", calls = { "ice", "drip" } },
	-- Halloran's Lab in the south cliffs (client/CliffLab): a low hum in the rock, slow glassy music.
	cliffLab = { bed = "catacombs", music = "iceCaveMusic", calls = {} },
	-- The Temple of the Stone Serpent (client/Serpent): dripping stone and low, far-off music.
	serpent = { bed = "sewer", music = "iceCaveMusic", calls = { "drip" } },
	-- The Ember Forge under Mount Ember (client/Forge): a low hum in the rock, slow far-off music.
	emberForge = { bed = "catacombs", music = "iceCaveMusic", calls = {} },
	-- Blackgull (client/Blackgull): the sea all round, and its gulls; inside, dripping stone.
	blackgull = { bed = "islandWaves", calls = { "gull" } },
	blackgullIn = { bed = "catacombs", music = "iceCaveMusic", calls = { "drip" } },
	-- (In Cell 313, no tune: the knocks on the pipe are there to be counted.)
	blackgullCell = { bed = "catacombs", calls = {} },
	-- Canary Deep under the Old Granite Quarry (client/Mine): dripping rock, and nothing else, so the
	-- canary's song is there to be followed.
	canarydeep = { bed = "catacombs", calls = { "drip" } },
	-- The Velora Motor Museum after dark (client/MotorNight): slow jazz, a long way off.
	motorNight = { music = "pastMusic", calls = {} },
	-- Station 13 (client/StationThirteen): old tiles, a drip, the hum of the tunnels.
	station13 = { bed = "catacombs", music = "iceCaveMusic", calls = { "drip" } },
	station13Train = { bed = "trainRide", calls = {} },
	station13Depot = { bed = "catacombs", music = "depotGuitar", calls = {} },
	-- Outside a Symphony Hall (client/LandmarkLife): its quartet in place of the game's music; the
	-- town's own birds and streets go on round it (open).
	symphony = { music = "symphonyMusic", calls = {}, open = true },
	-- The Lost Valley round it (client/LostValley): birds by day, and the river.
	valley = { calls = {} },
	valleyBirds = { bed = "valleyBirds", calls = {} },
	valleyRiver = { bed = "valleyRiver", calls = {} },
	-- The Catacombs' four levels, under the sewers (client/Catacombs; the Inferno's lava bed is its
	-- own loop there).
	catacombs = { bed = "catacombs", music = "sewerMusic", calls = { "drip" } },
	crypts = { bed = "sewer", music = "sewerMusic", calls = { "drip" } },
	dungeons = { bed = "catacombs", music = "sewerMusic", calls = { "drip", "rat" } },
	inferno = { music = "sewerMusic", calls = {} },
	-- The Endless Depths under them (client/Depths).
	depths = { bed = "catacombs", music = "sewerMusic", calls = { "drip" } },
	-- Mango Key, out at sea (client/IslandLife): its waves, gulls and a far-off steel drum, and
	-- its own island tune.
	island = { bed = "islandWaves", music = "islandMusic", calls = { "gull", "steelDrum" } },
	-- The Sundown Badlands (client/DesertLife): a soft wind over the sand, a far-off hawk.
	desert = { bed = "desertWind", calls = { "hawk" } },
	-- Its sandstorms (client/Sandglass), and the city under the Dune Sea (client/SandglassCity): a
	-- faint wind through old stone, sand trickling, slow glassy music.
	sandstorm = { bed = "sandstorm", calls = {} },
	sandglass = { bed = "catacombs", music = "iceCaveMusic", calls = {} },
	-- Snowcrest Peaks (client/SnowLife): a hush of mountain wind.
	snowcrest = { bed = "snowWind", calls = {} },
	-- Velora in 1955 (client/PastLife): crickets and a radio playing slow jazz; up the radio mast,
	-- the wind.
	-- Fathom, the town on the sea floor (client/Fathom): water moving all round, slow glassy music.
	fathom = { bed = "sewer", music = "iceCaveMusic", calls = {} },
	past = { bed = "pastEvening", music = "pastMusic", calls = {} },
	pastMast = { bed = "mastWind", calls = {} },
}
function PlaceSounds.place(name: string, at: (Vector3) -> number, bed: string?, calls: { string }?)
	local preset = (PRESETS :: any)[name]
	places[name] = {
		name = name,
		at = at,
		bed = bed or (preset and preset.bed),
		music = preset and preset.music,
		open = preset and preset.open,
		calls = calls or (preset and preset.calls) or {},
	}
end
function PlaceSounds.unplace(name: string)
	places[name] = nil
	shares[name] = nil
end

-- How far the outdoors is shut out (0 outside .. 1 deep underground): Sounds/Ambience scales the
-- town's beds and birds by 1 - this.
function PlaceSounds.cover(): number
	return cover
end

-- How much of a city is round you right now (0..1).
local cityNow = 0
function PlaceSounds.city(): number
	return cityNow
end

local function where(): Vector3?
	local me = Players.LocalPlayer
	local character = me and me.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		return root.Position
	end
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position
end

---------------------------------------------------------------------------------------------------
-- Calls: a short recording, from a point in the world (or everywhere, at nil).

local lastClip: { [string]: number } = {}

function PlaceSounds.call(name: string, at: Vector3?, loud: number?): Sound?
	local call = P.CALLS[name]
	if not call or #call.clips == 0 then
		return nil
	end
	local i = P.pick(#call.clips, lastClip[name], rng:NextNumber())
	lastClip[name] = i
	local clip = call.clips[i]
	local s = Mixer.sound(clip.id, Mixer.town, `Place {clip.name}`)
	if not s then
		return nil
	end
	s.Volume = P.gain(clip, call.target) * (loud or 1)
	s.PlaybackSpeed = rng:NextNumber(0.95, 1.05)
	local holder: Instance? = nil
	if at then
		local a = Instance.new("Attachment")
		a.Name = `Place {name}`
		a.WorldPosition = at
		a.Parent = workspace.Terrain
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 18
		s.RollOffMaxDistance = 240
		s.Parent = a
		holder = a
	end
	s:Play()
	local length = 12
	task.delay(0.5, function()
		if s.TimeLength > 0 then
			length = s.TimeLength / s.PlaybackSpeed
		end
		task.delay(math.max(0, length - 0.5) + 0.3, function()
			s:Destroy()
			if holder then
				holder:Destroy()
			end
		end)
	end)
	return s
end

-- Each call's own countdown; it only runs while the call is in earshot.
local due: { [string]: number } = {}
local function tick(name: string, dt: number, share: number): boolean
	if share < 0.05 then
		return false
	end
	local call = P.CALLS[name]
	if not call then
		return false
	end
	if due[name] == nil then
		due[name] = P.gap(call, rng:NextNumber()) * 0.5
	end
	due[name] -= dt
	if due[name] > 0 then
		return false
	end
	due[name] = P.gap(call, rng:NextNumber())
	return true
end

-- A point round p, `spread` studs out at most, at about head height.
local function around(p: Vector3, spread: number): Vector3
	local a = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(spread * 0.3, spread)
	return p + Vector3.new(math.cos(a) * r, rng:NextNumber(0, 6), math.sin(a) * r)
end

---------------------------------------------------------------------------------------------------
-- Beds: one looping recording each, at a share of its target loudness.

-- Two voices of the same recording take turns: a few seconds before one reaches its end, the
-- other starts from the top and they cross-fade, so a recording that wasn't cut to loop never
-- jumps or clicks at its seam.
type Voice = { sound: Sound, fade: number, want: number }
type Bed = { voices: { Voice }, active: number, gain: number, mix: number, playing: boolean }
local beds: { [string]: Bed } = {}
local SEAM = 3 -- seconds the two voices overlap

local function bed(name: string): Bed?
	if beds[name] then
		return beds[name]
	end
	local b = P.BEDS[name]
	if not b or #b.clips == 0 then
		return nil
	end
	local clip = b.clips[rng:NextInteger(1, #b.clips)]
	local voices: { Voice } = {}
	for k = 1, 2 do
		local s = Mixer.sound(clip.id, if b.music then Mixer.music else Mixer.town, `Place bed {clip.name} #{k}`)
		if not s then
			return nil
		end
		s.Looped = false
		s.Volume = 0
		table.insert(voices, { sound = s, fade = 0, want = 0 })
	end
	local made = { voices = voices, active = 1, gain = P.gain(clip, b.target), mix = 0, playing = false }
	beds[name] = made
	return made
end

-- tau: seconds it takes to follow (1.5 if left out).
local function drive(name: string, want: number, dt: number, tau: number?)
	local b = bed(name)
	if not b then
		return
	end
	b.mix += (want - b.mix) * (1 - math.exp(-dt / (tau or 1.5)))
	if b.mix < 0.003 and want < 0.003 then
		if b.playing then
			for _, v in b.voices do
				v.sound:Pause()
			end
			b.playing = false
		end
		return
	end
	local cur = b.voices[b.active]
	if not b.playing then
		b.playing = true
		local resumed = false
		for _, v in b.voices do
			if v.sound.IsPaused and v.sound.TimePosition > 0 then
				v.sound:Resume()
				resumed = true
			end
		end
		if not resumed then
			-- Start somewhere in the recording, so two visits don't sound the same.
			if cur.sound.TimeLength > SEAM * 3 then
				cur.sound.TimePosition = rng:NextNumber(0, cur.sound.TimeLength - SEAM * 2)
			end
			cur.want, cur.fade = 1, 1
			cur.sound:Play()
		end
	end
	-- Hand over to the other voice as this one nears its end (or if it stopped).
	local len = cur.sound.TimeLength
	if cur.sound.IsLoaded and ((len > SEAM * 3 and cur.sound.TimePosition >= len - SEAM) or not cur.sound.IsPlaying) then
		cur.want = 0
		b.active = 3 - b.active
		local nxt = b.voices[b.active]
		nxt.want = 1
		nxt.sound.TimePosition = 0
		nxt.sound:Play()
	end
	local a = 1 - math.exp(-dt / (SEAM / 3))
	local level = b.gain * math.sqrt(math.max(0, b.mix))
	for _, v in b.voices do
		v.fade += (v.want - v.fade) * a
		-- Equal-power fades, so neither the seam nor walking between places dips.
		v.sound.Volume = level * math.sqrt(math.max(0, v.fade))
		if v.want == 0 and v.fade < 0.003 and v.sound.IsPlaying then
			v.sound:Stop()
			v.fade = 0
		end
	end
end

---------------------------------------------------------------------------------------------------
-- What's going on round you.

-- Whether a Grand Prix heat is running (server/HubEvents' HubEvent attribute).
local function raceOn(): boolean
	local raw = workspace:GetAttribute("HubEvent")
	if type(raw) ~= "string" then
		return false
	end
	local ok, v = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return ok and type(v) == "table" and v.id == "race" and v.phase == "live" and type(v.heat) == "table"
end

-- The farmsteads' yard animals (hens in the coop's run, pigs in their pen, cows and sheep by the
-- barn), in the world.
type Yard = { kind: string, at: Vector3 }
local yards: { Yard } = {}
for _, f in Landscape.FARMS do
	local frame = CFrame.fromMatrix(Vector3.new(f.x, f.y, f.z), Vector3.new(f.ax, 0, f.az), Vector3.yAxis)
	for _, v in FarmProps.voices(f.kind, f.seed) do
		table.insert(yards, { kind = v.kind, at = (frame * CFrame.new(v.u, 2, v.v)).Position })
	end
end

-- Animals of a kind within reach of p, nearest first: the yards' and the fields' (client/Farmland).
local Farmland: any = nil
local function nearest(kind: string, p: Vector3, reach: number): Vector3?
	local best, bestD = nil, reach
	for _, v in yards do
		if v.kind == kind then
			local d = (v.at - p).Magnitude
			if d < bestD then
				best, bestD = v.at, d
			end
		end
	end
	if Farmland and Farmland.animalsNear then
		for _, a in Farmland.animalsNear(p, reach) do
			if a.kind == kind then
				local d = (a.at - p).Magnitude
				if d < bestD then
					best, bestD = a.at, d
				end
			end
		end
	end
	return best
end

local FARM_KINDS = { "cow", "sheep", "pig" }

-- How far p is from the nearest farmstead's yard.
local function farmDistance(p: Vector3): number
	local best = math.huge
	for _, f in Landscape.FARMS do
		local d = math.sqrt((f.x - p.X) ^ 2 + (f.z - p.Z) ^ 2)
		if d < best then
			best = d
		end
	end
	return best
end

-- A city car near p to sound its horn, not right on top of you.
local WorldLife: any = nil
local function hornFrom(p: Vector3): Vector3?
	if not WorldLife or not WorldLife.cityCars then
		return nil
	end
	local pick: { Vector3 } = {}
	for _, at in WorldLife.cityCars() do
		local d = (at - p).Magnitude
		if d > 25 and d < 160 then
			table.insert(pick, at)
		end
	end
	if #pick == 0 then
		return nil
	end
	return pick[rng:NextInteger(1, #pick)] + Vector3.new(0, 3, 0)
end

-- Whether you're inside a shop or up a tower (the street's sounds come through muffled).
local indoors: () -> boolean = function()
	return false
end

---------------------------------------------------------------------------------------------------

local wasRace = false
function PlaceSounds.start()
	pcall(function()
		WorldLife = require(script.Parent:WaitForChild("WorldLife")) :: any
	end)
	pcall(function()
		Farmland = require(script.Parent:WaitForChild("Farmland")) :: any
	end)
	pcall(function()
		local Interiors = require(script.Parent:WaitForChild("Interiors")) :: any
		local Lifts = require(script.Parent:WaitForChild("Lifts")) :: any
		indoors = function()
			return (Interiors.inside and Interiors.inside() ~= nil) or (Lifts.up and Lifts.up()) or false
		end
	end)
	pcall(function()
		local Ambience = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Ambience")) :: any
		Ambience.setCover(PlaceSounds.cover, PlaceSounds.city)
	end)
	local slow = 0
	local yardShare = 0
	local muffle = 0
	local race = false
	RunService.Heartbeat:Connect(function(dt)
		local on = Mixer.settings().town.on and not Mixer.muted() and not Mixer.held()
		level += ((if on then 1 else 0) - level) * (1 - math.exp(-dt / 0.8))
		local tunes = Mixer.settings().music.on and not Mixer.muted() and not Mixer.racing() and not Mixer.held()
		-- (Quicker out of the racing soundtrack's way, so the two never play over each other.)
		local quick = Mixer.racing()
		tuneLevel += ((if tunes then 1 else 0) - tuneLevel) * (1 - math.exp(-dt / (if quick then 0.2 else 0.8)))
		local p = where()
		-- The places under the world, how far they shut the outdoors out, and their own music
		-- (in the Music group, so the Music switch rules it; the game's music gives way to it,
		-- Mixer.under).
		local under, hush = 0, 0
		for name, place in places do
			local share = 0
			if p then
				local ok, s = pcall(place.at, p)
				share = if ok and type(s) == "number" then math.clamp(s, 0, 1) else 0
			end
			shares[name] = share
			hush = math.max(hush, share)
			if not place.open then
				under = math.max(under, share)
			end
		end
		cover += (under - cover) * (1 - math.exp(-dt / 0.6))
		hushed += (hush - hushed) * (1 - math.exp(-dt / 0.6))
		Mixer.setUnder(hushed)
		local wantTune: { [string]: number } = {}
		for name, place in places do
			if place.music then
				wantTune[place.music] = math.max(wantTune[place.music] or 0, (shares[name] or 0) * tuneLevel)
			end
		end
		for name, want in wantTune do
			drive(name, want, dt, if quick then 0.25 else nil)
		end
		if not p or level < 0.002 then
			for name in beds do
				if wantTune[name] == nil then
					drive(name, 0, dt)
				end
			end
			return
		end
		local outdoor = P.outdoor(cover)

		-- (Slower checks four times a second.)
		slow -= dt
		if slow <= 0 then
			slow = 0.25
			race = raceOn()
			if race and not wasRace then
				-- The crowd goes up as the lights go out.
				if P.raceAt(p.X, p.Z) > 0.05 then
					PlaceSounds.call("cheer", nil, P.raceAt(p.X, p.Z) * level)
				end
			end
			wasRace = race
		end
		muffle += ((if indoors() then 1 else 0) - muffle) * (1 - math.exp(-dt / 0.4))
		local street = level * outdoor * (1 - 0.6 * muffle)

		-- The city.
		local city = P.cityAt(p.X, p.Z)
		cityNow = city * outdoor
		local mix = P.cityMix(clock.nightAmount(clock.dayPhase()))
		drive("cityDay", street * city * mix.day, dt)
		drive("cityNight", street * city * mix.night, dt)
		drive("cityCrowd", street * city * mix.crowd, dt)
		if tick("pigeons", dt, street * city * mix.day) then
			PlaceSounds.call("pigeons", around(p, 45), street)
		end
		if tick("horn", dt, street * city) then
			local at = hornFrom(p)
			if at then
				PlaceSounds.call("horn", at, street)
			end
		end

		-- The Raceway.
		local track = P.raceAt(p.X, p.Z) * level * outdoor
		drive("raceCrowd", track * (if race then 1 else 0.35), dt)
		drive("raceEngines", track * (if race then 1 else 0), dt)
		if race and tick("cheer", dt, track) then
			PlaceSounds.call("cheer", nil, track)
		end

		-- The farmland's animals (only out past the towns, and not in a city).
		local country = outdoor > 0.5 and city < 0.2 and math.max(math.abs(p.X), math.abs(p.Z)) > Landscape.INNER - 200
		if slow == 0.25 then -- (the slow checks' frame)
			yardShare = if country then P.farmAt(farmDistance(p)) else 0
		end
		drive("farm", level * outdoor * yardShare, dt)
		if country then
			for _, kind in FARM_KINDS do
				if tick(kind, dt, level) then
					local at = nearest(kind, p, P.CALL_REACH)
					if at then
						PlaceSounds.call(kind, at, level)
					end
				end
			end
		end

		-- The places under the world.
		local wantBed: { [string]: number } = {}
		for name, place in places do
			local share = shares[name] or 0
			if place.bed then
				wantBed[place.bed] = math.max(wantBed[place.bed] or 0, share * level)
			end
			for _, c in place.calls do
				if tick(c, dt, share) then
					local call = P.CALLS[c]
					PlaceSounds.call(c, around(p, call and call.spread or 30), level * share)
				end
			end
		end
		-- (A place's bed is only made once someone registers that place; it fades out once left.)
		for name, want in wantBed do
			drive(name, want, dt)
		end
		for _, name in { "sewer", "iceCave", "catacombs", "islandWaves" } do
			if beds[name] and not wantBed[name] then
				drive(name, 0, dt)
			end
		end
	end)
end

-- A shop's door as you step in (client/Interiors), and a lift arriving (client/Lifts).
function PlaceSounds.door(at: Vector3?)
	if level > 0.05 then
		PlaceSounds.call("door", at, level)
	end
end
function PlaceSounds.ding(): boolean
	if level > 0.05 then
		return PlaceSounds.call("ding", nil, level) ~= nil
	end
	return false
end

return PlaceSounds
