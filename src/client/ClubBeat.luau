--!strict
-- The nightclub's beat, for its lights and dancers: the web game's lib/clubBeat.ts clubPulse and
-- scene/clubLeds.ts, on Roblox. The web's club track reports every note it plays to the lights;
-- here the club plays Kegan's recordings of those tracks (client/Sounds/Club), and shared/ClubCues
-- holds every note each recording plays (tools/club/cues.mjs), so the lights read the note at the
-- place in the recording you're hearing.
--
--   ClubBeat.pulse(wallMs) -> Pulse
--     step   goes up by one on every kick: the colours move on (the same for every player)
--     env    0..1 per kind of note (kick, bass, stab, acid, clap, hat, open, lead, perc), peaking
--            on each of its notes and dying away (a hat is a blink, a chord rings)
--     live   following the music you hear (false: too far off, or the sound's off: then a gentle
--            pulse on the track's tempo, kick only, as the web's muted club)
--     track  tonight's track (from 0; -1 with no music)
--     grid   0..1 through the beat, on the track's steady beat grid (for the dancers)
--     bpm
--   ClubBeat.colour(p, calm) -> (Color3 now, Color3 before this kick, seconds since the kick)
--   ClubBeat.glow(p, part, calm) -> 0..~2.3: how brightly the upper windows ("w") or the big front
--     LED window ("f") flash right now, each track its own way (clubLeds.ts LOOKS), before the night
--     fades it in. Reduce flashing (calm) keeps a steady glow and moves the colour on once a bar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cues = require(Shared:WaitForChild("ClubCues")) :: any

local ClubBeat = {}

ClubBeat.RAINBOW = {} :: { Color3 }
for i, hex in Cues.RAINBOW do
	ClubBeat.RAINBOW[i] = Color3.fromHex(hex)
end

local KINDS = { "kick", "bass", "stab", "acid", "clap", "hat", "open", "lead", "perc" }
ClubBeat.KINDS = KINDS
-- How fast each part's flash dies away (ms): clubBeat.ts FADE.
local FADE: { [string]: number } = { kick = 140, bass = 220, stab = 240, acid = 110, clap = 110, hat = 45, open = 150, lead = 180, perc = 90 }
-- No groove (the muted pulse): the kick alone (clubLeds.ts KICK).
local KICK_LOOK = { w = { kick = 1.6 }, f = { kick = 1.4 } }
-- Reduce flashing: a steady glow, no flashes (clubLeds.ts CALM_GLOW).
local CALM_GLOW = 0.3

export type Pulse = {
	step: number,
	env: { [string]: number },
	live: boolean,
	track: number,
	grid: number,
	bpm: number,
	sinceKick: number,
	untilKick: number,
	beatMs: number,
	beat: number, -- beats into the recording (whole), for the breakdowns' once-a-bar colour step
}

-- Each track's notes, unpacked once: per kind, the sixteenths it plays on and how strongly, and
-- the number of kicks before each sixteenth (so every player counts the same colour step).
type Track = {
	bpm: number,
	six: number, -- seconds a sixteenth
	swing: number,
	late: { [string]: number },
	amt: { [string]: { number } }, -- by kind, per sixteenth (from 1), 0..1
	kicksBefore: { number },
	kicks: number,
	total: number,
}
local tracks: { [number]: Track } = {}
local function track(idx: number): Track?
	local t = tracks[idx]
	if t then
		return t
	end
	local src = Cues.TRACKS[idx + 1]
	if not src then
		return nil
	end
	local total = Cues.CYCLE_BARS * 16
	local amt = {}
	for _, kind in KINDS do
		local s = src.notes[kind]
		if s then
			local list = table.create(total, 0)
			for i = 1, total do
				local c = string.byte(s, i) - 48
				list[i] = if c > 0 then c / 9 else 0
			end
			amt[kind] = list
		end
	end
	local kicksBefore = table.create(total + 1, 0)
	local k = 0
	local kick = amt.kick
	for i = 1, total do
		kicksBefore[i] = k
		if kick and kick[i] > 0 then
			k += 1
		end
	end
	kicksBefore[total + 1] = k
	t = { bpm = src.bpm, six = 60 / src.bpm / 4, swing = src.swing, late = src.late, amt = amt, kicksBefore = kicksBefore, kicks = k, total = total }
	tracks[idx] = t
	return t
end

-- When sixteenth i (from 0) of a pass is heard, in seconds from the pass's start.
local function heardAt(t: Track, i: number, kind: string): number
	return i * t.six + (if i % 2 == 1 then t.six * t.swing else 0) + (t.late[kind] or 0)
end

-- Where the music is: set by client/Sounds/Club (Club.where), or nil (the emulator), when the
-- wall clock alone places it.
local whereFn: ((number) -> (number, number, number, boolean))? = nil
function ClubBeat.follow(fn: (number) -> (number, number, number, boolean))
	whereFn = fn
end

local DAY_MS = 20 * 60000
-- The ClubSet track picker, for when no sound module is running (the emulator).
local function fallbackWhere(wall: number): (number, number, number, boolean)
	local ClubSet = require(Shared:WaitForChild("ClubSet")) :: any
	local night = math.floor(wall / DAY_MS)
	local idx = ClubSet.trackOf(night, #Cues.TRACKS)
	local t = track(idx)
	local length = if t then t.total * t.six else 120
	return idx, ((wall - night * DAY_MS) / 1000) % length, length, true
end

function ClubBeat.pulse(wall: number): Pulse
	local idx, at, _, live = (whereFn or fallbackWhere)(wall)
	local t = track(idx)
	local env: { [string]: number } = {}
	for _, kind in KINDS do
		env[kind] = 0
	end
	if not t then
		return { step = 0, env = env, live = false, track = -1, grid = 0, bpm = 120, sinceKick = 1, untilKick = math.huge, beatMs = 500, beat = 0 }
	end
	local beatS = t.six * 4
	local night = math.floor(wall / DAY_MS)
	-- Passes of the recording since the night began, so the colour step keeps counting all night.
	local passS = t.total * t.six
	local pass = math.floor(((wall - night * DAY_MS) / 1000) / passS)
	local grid = (at / beatS) % 1
	if not live then
		-- The gentle pulse on the track's tempo: a soft kick on every beat.
		local beat = math.floor(at / beatS)
		local since = (at - beat * beatS) * 1000
		env.kick = 0.3 * math.exp(-since / FADE.kick)
		return {
			step = night * 100000 + pass * t.total + beat,
			env = env,
			live = false,
			track = idx,
			grid = grid,
			bpm = t.bpm,
			sinceKick = since / 1000,
			untilKick = beatS - since / 1000,
			beatMs = beatS * 1000,
			beat = beat,
		}
	end
	local n = math.floor(at / t.six)
	-- Each kind's last note heard (looking back far enough for its flash to have died away).
	local sinceKick = math.huge
	local stepAt = t.kicksBefore[n + 1] or 0
	for kind, list in t.amt do
		local back = math.ceil(FADE[kind] * 3 / 1000 / t.six) + 2
		for j = 0, back do
			local i = n - j
			local wrapped = i
			local offset = 0
			if wrapped < 0 then
				wrapped += t.total
				offset = -passS
			end
			local a = list[wrapped + 1]
			if a > 0 then
				local when = heardAt(t, wrapped, kind) + offset
				local since = at - when
				if since >= 0 then
					env[kind] = a * math.exp(-since * 1000 / FADE[kind])
					if kind == "kick" then
						sinceKick = since
						-- The kick at sixteenth i has been heard: the colour has moved on.
						stepAt = (if i < 0 then t.kicksBefore[t.total + 1] - t.kicks else 0) + t.kicksBefore[wrapped + 1] + 1
					end
					break
				end
			end
		end
	end
	-- The next kick to come (up to two bars ahead), so the colour can start fading towards it a
	-- moment before it lands and be there on the beat rather than after it.
	local untilKick = math.huge
	local kick = t.amt.kick
	if kick then
		for i = n, n + 32 do
			local wrapped = i % t.total
			local a = kick[wrapped + 1]
			if a > 0 then
				local when = heardAt(t, wrapped, "kick") + (i - wrapped) * t.six
				if when > at then
					untilKick = when - at
					break
				end
			end
		end
	end
	return {
		step = night * 100000 + pass * t.kicks + stepAt,
		env = env,
		live = true,
		track = idx,
		grid = grid,
		bpm = t.bpm,
		sinceKick = sinceKick,
		untilKick = untilKick,
		beatMs = beatS * 1000,
		beat = math.floor(at / beatS),
	}
end

-- The club's colour (clubLeds.ts clubLedColor): every window the same colour of the rainbow,
-- moving on together on every kick (once a bar with Reduce flashing), sliding over in the first
-- moments after the kick rather than cutting.
function ClubBeat.colour(p: Pulse, calm: boolean): (Color3, Color3, number)
	local step = if calm then p.step // 4 else p.step
	local now = ClubBeat.RAINBOW[step % #ClubBeat.RAINBOW + 1]
	local before = ClubBeat.RAINBOW[(step - 1) % #ClubBeat.RAINBOW + 1]
	return now, before, p.sinceKick
end

-- How long a colour change takes (s), and how much of it comes before the kick: a short fade
-- through the hues between the two colours, half done a moment after the kick, so the colour
-- lands on the bass you hear (an easing that only starts on the kick and trails after it reads
-- as late). The rest of the beat the colour holds.
ClubBeat.FADE_BEATS = 0.45
ClubBeat.FADE_MIN, ClubBeat.FADE_MAX = 0.12, 0.24
ClubBeat.FADE_LEAD = 0.45

local function hueLerp(a: Color3, b: Color3, f: number): Color3
	local ah, as, av = a:ToHSV()
	local bh, bs, bv = b:ToHSV()
	local dh = (bh - ah + 0.5) % 1 - 0.5
	return Color3.fromHSV((ah + dh * f) % 1, as + (bs - as) * f, av + (bv - av) * f)
end
ClubBeat.hueLerp = hueLerp

-- Which colour step the club is on this moment and how far it has faded over to it from the one
-- before (0..1, eased): the change is spread over a few frames either side of each kick
-- (clubLedColor with the cut softened). The windows' colour and the dance floor's tiles share it.
function ClubBeat.fade(p: Pulse): (number, number)
	local since = p.sinceKick
	local beatS = p.beatMs / 1000
	local w = math.clamp(beatS * ClubBeat.FADE_BEATS, ClubBeat.FADE_MIN, ClubBeat.FADE_MAX)
	local lead = w * ClubBeat.FADE_LEAD
	local step, f
	if p.untilKick < lead then
		step, f = p.step + 1, (lead - p.untilKick) / w
	elseif since < w - lead then
		step, f = p.step, (since + lead) / w
	else
		return p.step, 1
	end
	f = math.clamp(f, 0, 1)
	return step, f * f * (3 - 2 * f)
end

-- The club's colour this moment (ClubBeat.fade over the rainbow).
-- (Reduce flashing moves on once a bar: client/ClubLife glides that slowly instead.)
function ClubBeat.blend(p: Pulse): Color3
	local step, f = ClubBeat.fade(p)
	local n = #ClubBeat.RAINBOW
	local to = ClubBeat.RAINBOW[step % n + 1]
	if f >= 1 then
		return to
	end
	return hueLerp(ClubBeat.RAINBOW[(step - 1) % n + 1], to, f)
end

-- How brightly the rooftop dance floor glows right now (0.5..~1.3): a steady glow that punches up
-- on every kick and swells with the bassline you hear, so from the town view the floor you see
-- from above pumps with the low end. Muted (not live): a soft pulse on the beat.
-- The other notes (chords, leads, claps) lift it a little too, so it still breathes in a
-- breakdown with no kick.
ClubBeat.FLOOR = { base = 0.5, kick = 0.6, bass = 0.3, notes = 0.3 }
local NOTES = { "stab", "lead", "acid", "clap", "open", "perc" }
function ClubBeat.floor(p: Pulse): number
	local k = ClubBeat.FLOOR
	local other = 0
	for _, kind in NOTES do
		other = math.max(other, p.env[kind] or 0)
	end
	return k.base + k.kick * (p.env.kick or 0) + k.bass * (p.env.bass or 0) + k.notes * other
end

-- In a breakdown (no kick for two beats or more) the kick count stands still, so the dance floor
-- would hold one colour: there it moves on once a bar instead, on the beat grid, fading over
-- BREAK_FADE seconds. ClubLife keeps the bars it has added, so the floor never jumps back when
-- the kick returns.
ClubBeat.BREAK_FADE = 0.35
function ClubBeat.inBreak(p: Pulse): boolean
	return p.live and p.sinceKick > 2 * p.beatMs / 1000
end

-- How much the music flashes one part of the club (clubLeds.ts flashOf).
function ClubBeat.glow(p: Pulse, which: string, calm: boolean): number
	if calm then
		return CALM_GLOW
	end
	local look = if p.live and Cues.LOOKS[p.track + 1] then Cues.LOOKS[p.track + 1] else KICK_LOOK
	local mix = look[which] or {}
	local v = 0
	for kind, w in mix do
		v += w * (p.env[kind] or 0)
	end
	return v
end

return ClubBeat
