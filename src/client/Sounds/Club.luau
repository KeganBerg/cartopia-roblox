--!strict
-- The nightclub's music, as the web game's lib/clubSet.ts picks it: while the club is open (at
-- night) it plays one track all night, a different one each night, from Kegan's recordings of the
-- web's eighteen club tracks (01-deep ... 18-witch). The track and where it is come from the town
-- clock, so every player hears the same moment of the same track: night n plays trackOf(n), and
-- the track has been looping since the night began.
--
-- Where it plays (Kegan, 2026-12-18, shared/ClubHear): in the town view over a town with a club,
-- and on foot or driving anywhere inside the limits of a town (yours or another player's) that has
-- one; soft, a little louder by the club's door, fading out as you leave the town. It takes the
-- town music's place (Music.duck). It follows the Town sounds switch and slider, is quiet during
-- races and arcade games and underground, and stops under Rave Mode (Rave has the music then).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("AudioAssets")) :: any
local Game = Shared:WaitForChild("Game")
local clock = require(Game:WaitForChild("clock")) :: any
local store = require(Game:WaitForChild("store")) :: any
local ClubSet = require(Shared:WaitForChild("ClubSet")) :: any
local RaveTime = require(Shared:WaitForChild("RaveTime")) :: any
local Mixer = require(script.Parent.Mixer)
local Music = require(script.Parent.Music)
local ClubHear = require(Shared:WaitForChild("ClubHear")) :: any

local Club = {}

-- The tracks in the web's GROOVES order (clubGrooves.ts), which the recordings are numbered by.
type Track = { key: string, id: number, start: number, length: number }
local TRACKS: { Track } = {}
for key, e in Assets.club do
	if e.loop then
		table.insert(TRACKS, { key = key, id = e.id, start = e.loop.start, length = e.loop.length })
	end
end
table.sort(TRACKS, function(a, b)
	return a.key < b.key
end)

function Club.trackOf(night: number): number
	return ClubSet.trackOf(night, #TRACKS)
end

-- The towns with a club (shared/ClubHear.Town), by their Workspace.Towns folder, looked over
-- once a second: every town's buildings are drawn by the server (TownView), so a visited town's
-- club counts as your own does.
local towns: { any } = {}
local byFolder: { [Instance]: any } = {}
local function scanTowns()
	towns, byFolder = {}, {}
	local folder = workspace:FindFirstChild("Towns")
	if not folder then
		return
	end
	for _, f in folder:GetChildren() do
		local origin = f:GetAttribute("Origin")
		local tile = f:GetAttribute("TileSize")
		local grid = f:GetAttribute("Grid")
		local buildings = f:FindFirstChild("Buildings")
		if typeof(origin) ~= "Vector3" or type(tile) ~= "number" or type(grid) ~= "number" or not buildings then
			continue
		end
		local clubs = {}
		-- Where the server says the clubs are (server/TownView): the building models only stream
		-- in near the player, so a far club's model isn't here even when you're in its town.
		local listed = f:GetAttribute("Clubs")
		if type(listed) == "string" then
			for xs, zs in string.gmatch(listed, "(-?[%d%.]+),(-?[%d%.]+)") do
				table.insert(clubs, { x = tonumber(xs) :: number, z = tonumber(zs) :: number })
			end
		end
		for _, m in (if type(listed) == "string" then {} else buildings:GetChildren()) do
			if m:GetAttribute("Def") == "club" then
				local hit = m:FindFirstChild("Hit")
				local at = if hit and hit:IsA("BasePart") then hit.Position elseif m:IsA("Model") then m:GetPivot().Position else origin
				table.insert(clubs, { x = at.X, z = at.Z })
			end
		end
		local t = { x = origin.X, z = origin.Z, half = grid * tile / 2, tile = tile, clubs = clubs }
		byFolder[f] = t
		if #clubs > 0 then
			table.insert(towns, t)
		end
	end
end

-- The town camera (client/TownCamera), found once it's loaded (it needs Sounds/Mixer first).
local TownCamera: any = nil
local Town: any = nil

-- The club track's volume and how much it takes the town music's place, where you are.
local function level(): (number, number)
	if not clock.isNight() then
		return 0, 0
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return 0, 0
	end
	local p = cam.Focus.Position
	local view = nil
	if TownCamera and not TownCamera.isWalking() then
		-- The bird's-eye town view: over the town it's looking at (a visited one, or your own).
		local f = TownCamera.focus() or (Town and Town.folder())
		view = f and byFolder[f]
	end
	return ClubHear.level(towns, p.X, p.Z, view)
end

-- How far the recording you hear is ahead of the wall clock (s), smoothed (as Sounds/Rave's), so
-- the club's lights land on the notes you hear rather than on a timer beside them.
local heard = 0
local heardWant: number? = nil
local audible = false

local rave = false
function Club.rave(on: boolean)
	rave = on
end

local current: Track? = nil
local sound: Sound? = nil

-- Where tonight's track is at wall-clock `wall` (ms): its number (from 0, clubGrooves.ts order),
-- the seconds into its recording, its length, and whether this player hears it (near the club,
-- sound on; otherwise the place is the wall clock's, which every player shares). The club's
-- lights and dancers (client/ClubBeat) follow it.
function Club.where(wall: number): (number, number, number, boolean)
	local night = math.floor(wall / clock.DAY_MS)
	local idx = Club.trackOf(night)
	local track = TRACKS[idx + 1]
	local length = if track then track.length else 120
	local at = ((wall - night * clock.DAY_MS) / 1000) % length
	if audible then
		at = (at + heard) % length
	end
	return idx, at, length, audible
end
local function stop()
	if sound then
		sound:Destroy()
	end
	sound = nil
	current = nil
end

function Club.start()
	if #TRACKS == 0 then
		return
	end
	task.spawn(function()
		local ok, cam = pcall(require, script.Parent.Parent:WaitForChild("TownCamera") :: any)
		if ok then
			TownCamera = cam
		end
		local ok2, town = pcall(require, script.Parent.Parent:WaitForChild("Town") :: any)
		if ok2 then
			Town = town
		end
	end)
	local acc = 0
	local scanAcc = math.huge
	local n = 0
	local sinceSeek = math.huge
	RunService.Heartbeat:Connect(function(dt)
		sinceSeek += dt
		scanAcc += dt
		if scanAcc >= 1 then
			scanAcc = 0
			scanTowns()
		end
		-- Where you are only changes as the camera moves; once every few frames is plenty.
		acc += dt
		if acc >= 0.1 then
			acc = 0
			local gate = if rave or Mixer.racing() or Mixer.held() or Mixer.muted() or not Mixer.settings().town.on then 0 else 1 - Mixer.under()
			local volume, presence = level()
			n = volume * gate
			Music.duck(presence * gate)
		end
		-- Ease the lights' clock onto the sound (a quarter second), jump if it's well out.
		if heardWant then
			if math.abs(heardWant - heard) > 0.25 then
				heard = heardWant
			else
				heard += (heardWant - heard) * (1 - math.exp(-dt / 0.25))
			end
		end
		heardWant = nil
		audible = false
		if n <= 0.001 then
			if sound then
				Mixer.ease(sound, 0, 0.3, dt)
				if sound.Volume < 0.005 then
					stop()
				end
			end
			return
		end
		local wall = DateTime.now().UnixTimestampMillis
		local night = math.floor(wall / clock.DAY_MS)
		local track = TRACKS[Club.trackOf(night) + 1]
		if track ~= current or not sound then
			stop()
			if track.id == 0 then
				return
			end
			current = track
			sound = Mixer.sound(track.id, Mixer.town, `Club {track.key}`)
			if not sound then
				return
			end
			Mixer.region(sound, track.start, track.length, true)
			-- Start it where everyone is in tonight's track, rather than seeking once it plays.
			sound.TimePosition = track.start + ((wall - night * clock.DAY_MS) / 1000) % track.length
			sound:Play()
			sinceSeek = 0
		end
		local s = sound :: Sound
		-- Where everyone is in tonight's track: looping since the night began.
		local want = track.start + ((wall - night * clock.DAY_MS) / 1000) % track.length
		local off = RaveTime.drift(s.TimePosition, want, track.length)
		if s.IsLoaded and ClubHear.needsSeek(off, sinceSeek) then
			-- Well out (still loading when it started, or a real hitch): back onto the clock, once.
			s.TimePosition = want
			sinceSeek = 0
		elseif s.IsLoaded and s.IsPlaying and sinceSeek > 0.5 then
			heardWant = off
			audible = n > 0.05
		end
		Mixer.ease(s, n * ClubHear.GAIN, 0.5, dt)
	end)
end

return Club
