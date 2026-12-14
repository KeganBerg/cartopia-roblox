-- Engine click check (blank Baseplate only, never the Cartopia place).
-- Plays back, frame by frame, exactly what the game's new client/EngineSound did on a 62-second
-- drive (trace.txt, from the emulator: each voice's volume, playback speed and start position
-- every 1/60 s) through AudioPlayers, measures the mix with an AudioAnalyzer every frame, and
-- then does the same for 15 seconds of the OLD engine (a short loop on repeat + gear clunks) as a
-- control. Results go to _G.ENGINE_CHECK (a string) when _G.ENGINE_CHECK_DONE is true.
--
-- Needs _G.ENGINE_TRACE = the contents of trace.txt (set it first, in chunks if need be).

local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local root = Instance.new("Folder")
root.Name = "EngineCheck"
root.Parent = SoundService

local function wire(a, b)
	local w = Instance.new("Wire")
	w.SourceInstance, w.TargetInstance = a, b
	w.Parent = root
end

local mix = Instance.new("AudioFader")
mix.Parent = root
local an = Instance.new("AudioAnalyzer")
an.SpectrumEnabled = true
an.Parent = root
-- Silent: the output is there only so the graph runs; a fader at 0 in front of it means nothing
-- reaches the speakers (Kegan may be playing on this PC). The analyzer listens before the fader.
local mute = Instance.new("AudioFader")
mute.Volume = 0
mute.Parent = root
local out = Instance.new("AudioDeviceOutput")
out.Parent = root
wire(mix, an)
wire(mix, mute)
wire(mute, out)

local function player(id)
	local p = Instance.new("AudioPlayer")
	p.AssetId = "rbxassetid://" .. id
	p.Volume = 0
	p.Looping = false
	p.Parent = root
	wire(p, mix)
	return p
end

-- Parse the trace.
local trace = _G.ENGINE_TRACE
local F = tonumber(trace:match("F=(%d+)"))
local voices, events = {}, {}
for line in trace:gmatch("[^\n]+") do
	local k, id, name, vol = line:match("^V(%d+)|(%d+)|([^|]+)|(.+)$")
	if k then
		local v = { id = tonumber(id), name = name, vol = {}, spd = {} }
		for x in vol:gmatch("[^,]+") do
			table.insert(v.vol, tonumber(x) / 1e4)
		end
		voices[tonumber(k)] = v
	end
	local ks, spd = line:match("^S(%d+)|(.+)$")
	if ks then
		local v = voices[tonumber(ks)]
		for x in spd:gmatch("[^,]+") do
			table.insert(v.spd, tonumber(x) / 1e3)
		end
	end
	local ev = line:match("^E|(.*)$")
	if ev then
		for f, vk, a, p in ev:gmatch("(%d+),(%d+),(%a+),([%d%.]*)") do
			events[tonumber(f)] = events[tonumber(f)] or {}
			table.insert(events[tonumber(f)], { v = tonumber(vk), a = a, p = tonumber(p) })
		end
	end
end
for _, v in voices do
	v.p = player(v.id)
end
-- Wait for every recording to load.
local t0 = os.clock()
for _, v in voices do
	while not v.p.IsReady and os.clock() - t0 < 30 do
		task.wait(0.1)
	end
end

local rows = {} -- per frame: { t, peak, rms, spectrum bands... , segment }
local function bands(spec)
	-- 16 log-spaced bands over the spectrum (bin 1 .. #spec), as dB.
	local n = #spec
	local res = {}
	for b = 1, 16 do
		local lo = math.floor(n ^ ((b - 1) / 16))
		local hi = math.max(lo, math.floor(n ^ (b / 16)))
		local e = 0
		for i = math.max(1, lo), math.min(n, hi) do
			e += spec[i] * spec[i]
		end
		res[b] = math.floor(10 * math.log10(e + 1e-12) + 0.5)
	end
	return res
end
local function sample(seg)
	local spec = an:GetSpectrum()
	local hi = 0
	local n = #spec
	for i = math.floor(n * 0.125), n do -- above ~3 kHz
		hi += spec[i] * spec[i]
	end
	table.insert(rows, { seg = seg, peak = an.PeakLevel, rms = an.RmsLevel, hi = hi, bands = bands(spec) })
end

-- 1) The new engine, frame by frame.
local frame = 0
local done = false
local conn
conn = RunService.Heartbeat:Connect(function()
	frame += 1
	if frame > F then
		conn:Disconnect()
		done = true
		return
	end
	for _, e in events[frame] or {} do
		local v = voices[e.v]
		if v then
			if e.a == "play" then
				v.p.TimePosition = e.p or 0
				v.p:Play()
			elseif e.a == "resume" then
				v.p:Play()
			else
				v.p:Stop()
				if e.a == "stop" then
					v.p.TimePosition = 0
				end
			end
		end
	end
	for _, v in voices do
		v.p.Volume = v.vol[frame] or 0
		v.p.PlaybackSpeed = math.max(0.1, v.spd[frame] or 1)
	end
	sample("new")
end)
while not done do
	task.wait(0.1)
end
for _, v in voices do
	v.p:Stop()
end
task.wait(1)

-- 2) The OLD engine as a control: the B58 1500 rpm loop (a few seconds long) on repeat, pitched
-- the old way, snapping down at each shift, with the gear-change clunk.
local old = player(70477102643950)
old.Looping = true
local clunk = player(9116498925)
local t = 0
local OLDGAIN = 10 ^ ((-37 - -23.8) / 20)
old:Play()
local oconn
local odone = false
local shiftAt = 0
oconn = RunService.Heartbeat:Connect(function(dt)
	t += dt
	if t > 15 then
		oconn:Disconnect()
		odone = true
		return
	end
	-- Revs climb 2000 -> 6500 over 2.5 s, snap to 4200, climb again (a gear each 2.5 s).
	local g = t % 2.5
	local rpm = 2000 + 4500 * (g / 2.5)
	if t > 2.5 then
		rpm = 4200 + 2300 * (g / 2.5)
	end
	old.PlaybackSpeed = math.clamp((rpm / 1500) ^ 0.8, 0.6, 2)
	old.Volume = OLDGAIN
	if t - shiftAt >= 2.5 then
		shiftAt = t
		clunk.TimePosition = 0
		clunk.Volume = 10 ^ ((-46 - -44.4) / 20)
		clunk:Play()
	end
	sample("old")
end)
while not odone do
	task.wait(0.1)
end
old:Stop()

-- Click metrics, full frame rate: a click is a frame whose high band (above ~3 kHz) jumps far over
-- its neighbours (spectral flux spike), or whose peak jumps far over its RMS (crest).
local function metrics(seg)
	local list = {}
	for _, r in rows do
		if r.seg == seg then
			table.insert(list, r)
		end
	end
	local spikes, crestSpikes, worst = 0, 0, {}
	for i, r in list do
		local around = {}
		for j = math.max(1, i - 15), math.min(#list, i + 15) do
			if j ~= i then
				table.insert(around, list[j].hi)
			end
		end
		table.sort(around)
		local med = around[math.max(1, #around // 2)] or 0
		local ratio = if med > 0 then r.hi / med else 0
		local crest = if r.rms > 1e-6 then r.peak / r.rms else 0
		if ratio > 4 and r.hi > 1e-9 then
			spikes += 1
			table.insert(worst, { i = i, ratio = ratio, crest = crest })
		end
		if crest > 6 then
			crestSpikes += 1
		end
	end
	table.sort(worst, function(a, b)
		return a.ratio > b.ratio
	end)
	local top = {}
	for k = 1, math.min(10, #worst) do
		table.insert(top, string.format("%.2fs x%.1f crest %.1f", worst[k].i / 60, worst[k].ratio, worst[k].crest))
	end
	return string.format("%s: %d frames, %d high-band spikes (>4x neighbours), %d crest>6 frames; worst: %s", seg, #list, spikes, crestSpikes, table.concat(top, " | "))
end

-- Compact data for the pictures: every 6 frames (0.1 s), the max over those frames of peak, rms
-- (dBFS) and each band (dB).
local function db(x)
	return math.floor(20 * math.log10(math.max(x, 1e-6)) + 0.5)
end
local data = {}
for i = 1, #rows, 6 do
	local pk, rm, bs = 0, 0, {}
	for j = i, math.min(#rows, i + 5) do
		local r = rows[j]
		pk = math.max(pk, r.peak)
		rm = math.max(rm, r.rms)
		for b = 1, 16 do
			bs[b] = math.max(bs[b] or -999, r.bands[b])
		end
	end
	table.insert(data, rows[i].seg .. " " .. db(pk) .. " " .. db(rm) .. " " .. table.concat(bs, " "))
end

_G.ENGINE_CHECK = metrics("new") .. "\n" .. metrics("old") .. "\nDATA (0.1 s rows: seg peakdB rmsdB 16 bands dB)\n" .. table.concat(data, "\n")
_G.ENGINE_CHECK_DONE = true
root:Destroy()
old:Destroy()
