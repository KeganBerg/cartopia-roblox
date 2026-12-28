--!strict
-- Where the game's sound goes, and the player's sound settings (the web's Menu > Settings: Music
-- and Town sounds each on/off with a volume, and an Effects volume), kept with their account.
--
-- Everything plays through SoundService.Cartopia, the group the Sound switch mutes, split into
-- Music, Town (weather and the club), Effects and Voice. The players (Music, Ambience, Club, Rave)
-- each fade their own sounds; the groups carry the player's sliders.
--
-- Mixer.hold(key, true) quiets the town's music and sounds, as the web does during races and
-- arcade games (its renderGate): TownCamera's setPaused holds it while another screen has the camera.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Mixer = {}

local function group(name: string, parent: Instance): SoundGroup
	local g = parent:FindFirstChild(name)
	if g and g:IsA("SoundGroup") then
		return g
	end
	local made = Instance.new("SoundGroup")
	made.Name = name
	made.Volume = 1
	made.Parent = parent
	return made
end

local master = group("Cartopia", SoundService)
Mixer.master = master
Mixer.music = group("Music", master)
Mixer.town = group("Town", master)
Mixer.effects = group("Effects", master)
Mixer.voice = group("Voice", master)

-- Kegan (2026-12-14): "a vibey game": every sound soft and lo-fi, chill and cozy: warm, the harsh highs rolled off,
-- nothing piercing. One shared pass on the groups rather than sound by sound:
--   - the whole mix (music included) through a gentle tilt: highs down, a touch of warmth low;
--   - effects and the world's sounds rolled off further, and squeezed a little so a loud one
--     (a crash, a fanfare) never jumps out;
--   - effects a little quieter under the player's own Effects slider.
Mixer.WARM = {
	all = { low = 1.5, mid = -0.5, high = -6 },
	effects = { low = 0, mid = -1, high = -4, gain = 0.8 },
	town = { low = 0, mid = -0.5, high = -3 },
	squeeze = { threshold = -20, ratio = 3, attack = 0.012, release = 0.2 },
}

local function eq(g: SoundGroup, b: { low: number, mid: number, high: number })
	pcall(function()
		local e = g:FindFirstChild("Warm") or Instance.new("EqualizerSoundEffect")
		e.Name = "Warm"
		e.LowGain, e.MidGain, e.HighGain = b.low, b.mid, b.high
		e.Priority = 1
		e.Parent = g
	end)
end
local function squeeze(g: SoundGroup)
	pcall(function()
		local c = g:FindFirstChild("Soft") or Instance.new("CompressorSoundEffect")
		c.Name = "Soft"
		c.Threshold = Mixer.WARM.squeeze.threshold
		c.Ratio = Mixer.WARM.squeeze.ratio
		c.Attack = Mixer.WARM.squeeze.attack
		c.Release = Mixer.WARM.squeeze.release
		c.Priority = 2
		c.Parent = g
	end)
end
eq(master, Mixer.WARM.all)
eq(Mixer.effects, Mixer.WARM.effects)
squeeze(Mixer.effects)
eq(Mixer.town, Mixer.WARM.town)
squeeze(Mixer.town)

-- The sounds themselves live here (a Sound plays everywhere when it isn't in a part).
local holder = SoundService:FindFirstChild("CartopiaSounds") or Instance.new("Folder")
holder.Name = "CartopiaSounds"
holder.Parent = SoundService
Mixer.holder = holder

-- on: the Sound switch (everything); effectsOn: the Effects row's own button (its volume is kept).
export type Settings = { on: boolean, effectsOn: boolean, music: { on: boolean, volume: number }, town: { on: boolean, volume: number }, effects: number }
-- The web's defaults: music on at half, town sounds on and fairly quiet, effects full.
local settings: Settings = { on = true, effectsOn = true, music = { on = true, volume = 0.5 }, town = { on = true, volume = 0.7 }, effects = 1 }

local changed = Instance.new("BindableEvent")
Mixer.changed = changed.Event

local function apply()
	master.Volume = if settings.on then 1 else 0
	Mixer.music.Volume = if settings.music.on then settings.music.volume else 0
	Mixer.town.Volume = if settings.town.on then settings.town.volume else 0
	Mixer.effects.Volume = if settings.effectsOn then settings.effects * Mixer.WARM.effects.gain else 0
end

function Mixer.settings(): Settings
	return settings
end

local function clamp01(v: any, fallback: number): number
	return if type(v) == "number" and v == v then math.clamp(v, 0, 1) else fallback
end

local function read(raw: any): Settings
	local t = if type(raw) == "table" then raw else {}
	local m = if type(t.music) == "table" then t.music else {}
	local w = if type(t.town) == "table" then t.town else {}
	return {
		on = t.on ~= false,
		effectsOn = t.effectsOn ~= false,
		music = { on = if type(m.on) == "boolean" then m.on else true, volume = clamp01(m.volume, 0.5) },
		town = { on = if type(w.on) == "boolean" then w.on else true, volume = clamp01(w.volume, 0.7) },
		effects = clamp01(t.effects, 1),
	}
end

-- Saved with the account by the server (server/Prefs), a moment after the last change.
-- (Nothing is sent before the saved settings are in, or the defaults would be kept over them.)
local ready = false
local early: { any } = {}
local saving = false
local function save()
	if saving or not ready then
		return
	end
	saving = true
	task.delay(0.5, function()
		saving = false
		local remotes = ReplicatedStorage:FindFirstChild("Cartopia")
		local prefs = remotes and remotes:FindFirstChild("Prefs")
		if prefs and prefs:IsA("RemoteEvent") then
			prefs:FireServer(settings)
		end
	end)
end

-- Mixer.set({ music = { on = false } }) or { effects = 0.5 }: changes only what's given.
function Mixer.set(patch: any)
	if not ready then
		table.insert(early, patch)
	end
	local next = read({
		on = if patch.on ~= nil then patch.on else settings.on,
		effectsOn = if patch.effectsOn ~= nil then patch.effectsOn else settings.effectsOn,
		music = if patch.music then { on = if patch.music.on ~= nil then patch.music.on else settings.music.on, volume = patch.music.volume or settings.music.volume } else settings.music,
		town = if patch.town then { on = if patch.town.on ~= nil then patch.town.on else settings.town.on, volume = patch.town.volume or settings.town.volume } else settings.town,
		effects = if patch.effects ~= nil then patch.effects else settings.effects,
	})
	settings = next
	apply()
	changed:Fire()
	save()
end

-- Every sound setting back to how it started.
function Mixer.reset()
	Mixer.set(read(nil))
end

-- The Sound switch (Hud's button and the Menu's) turns the whole group down to 0, kept like the rest.
function Mixer.muted(): boolean
	return not settings.on
end
function Mixer.mute(on: boolean)
	Mixer.set({ on = not on })
end

local holds: { [string]: boolean } = {}
local holdChanged = Instance.new("BindableEvent")
Mixer.holdChanged = holdChanged.Event
function Mixer.hold(key: string, on: boolean)
	if (holds[key] == true) == on then
		return
	end
	holds[key] = if on then true else nil
	holdChanged:Fire()
end
function Mixer.held(): boolean
	return next(holds) ~= nil
end

-- How far down you are in a place with a soundscape of its own (the sewers under Velora, the
-- ice cave), 0..1. client/PlaceSounds sets it; the game's music, Rave Mode's, the club's and the
-- Hub's crowd give way by that much, so down there only the place's own sounds and music play
-- (Kegan, 2026-12-14). The town's outdoor beds and birds follow PlaceSounds.cover, the same thing.
local under = 0
function Mixer.setUnder(v: number)
	under = math.clamp(v, 0, 1)
end
function Mixer.under(): number
	return under
end

-- Whether the racing soundtrack is playing (client/Sounds/Race sets it): the club's music, After
-- Dark's, Rave Mode's and the places' own tunes give way to it.
local racing = false
function Mixer.setRacing(on: boolean)
	racing = on
end
function Mixer.racing(): boolean
	return racing
end

-- A Sound for an uploaded asset (id 0: not uploaded yet, so nil), in a group.
function Mixer.sound(id: number, into: SoundGroup, name: string?): Sound?
	if id == 0 then
		return nil
	end
	local s = Instance.new("Sound")
	-- Somewhere sounds can't play (the preview emulator, tools/emulate): nothing to play.
	if not pcall(function()
		return s.Play
	end) then
		s:Destroy()
		return nil
	end
	s.Name = name or tostring(id)
	s.SoundId = `rbxassetid://{id}`
	s.SoundGroup = into
	s.Volume = 0
	s.Parent = holder
	return s
end

-- Plays only the part of a sprite from start for length seconds (looping it, if loop).
function Mixer.region(s: Sound, start: number, length: number, loop: boolean?)
	s.PlaybackRegionsEnabled = true
	if loop then
		s.Looped = true
		s.LoopRegion = NumberRange.new(start, start + length)
		s.PlaybackRegion = NumberRange.new(math.max(0, start - 0.5), start + length + 0.5)
	else
		s.PlaybackRegion = NumberRange.new(start, start + length)
	end
end

-- Eases a sound's volume towards v, with a time constant of tau seconds, over dt seconds.
function Mixer.ease(s: Sound, v: number, tau: number, dt: number)
	local a = 1 - math.exp(-dt / math.max(tau, 0.001))
	s.Volume += (v - s.Volume) * a
end

-- The settings the server kept for this account, once they arrive.
local me = Players.LocalPlayer
local function loaded()
	local raw = me:GetAttribute("SoundPrefs")
	if type(raw) == "string" then
		local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok then
			settings = read(data)
			ready = true
			-- What they changed before it came in goes on top.
			local again = early
			early = {}
			for _, patch in again do
				Mixer.set(patch)
			end
			apply()
			changed:Fire()
		end
	end
end
-- Reads the SoundPrefs attribute again (it does so by itself when the attribute changes).
Mixer.load = loaded
apply()
if me then
	loaded()
	me:GetAttributeChangedSignal("SoundPrefs"):Connect(loaded)
end

return Mixer
