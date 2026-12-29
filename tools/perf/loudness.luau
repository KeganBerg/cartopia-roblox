-- How loud sounds really are, and whether they load. Studio, PLAY SOLO, run on the CLIENT (sounds
-- don't play in Edit mode); a blank baseplate will do. dBFS is about 20*log10(mean
-- PlaybackLoudness) - 59, as shared/PlaceSounds' rms. All play at once, silent to you:
-- PlaybackLoudness is read before the group, which is turned right down. About 35 seconds.
local IDS = _G.SOUND_IDS or { quartet = 1843536527, gymnopedie = 1837474061, blastoff = 9125975455, shuttle = 9125945407 }
local group = Instance.new("SoundGroup")
group.Volume = 0.001
group.Parent = game:GetService("SoundService")
local left = 0
for name, id in IDS do
	left += 1
	task.spawn(function()
		local s = Instance.new("Sound")
		s.SoundId = "rbxassetid://" .. id
		s.Volume = 1
		s.SoundGroup = group
		s.Parent = workspace
		local t0 = os.clock()
		while not s.IsLoaded and os.clock() - t0 < 10 do
			task.wait(0.1)
		end
		if s.IsLoaded then
			local v, len = {}, s.TimeLength
			for _, at in if len < 40 then { 0 } else { 2, len * 0.3, len * 0.6, len - 14 } do
				s:Play()
				s.TimePosition = at
				task.wait(0.2)
				local t = os.clock()
				while os.clock() - t < (if len < 40 then math.min(len - 0.5, 28) else 7) do
					table.insert(v, s.PlaybackLoudness)
					task.wait(0.05)
				end
				s:Stop()
			end
			local sum, quiet, worst = 0, 0, 0
			for _, x in v do
				sum += x
				quiet = if x < 2 then quiet + 1 else 0
				worst = math.max(worst, quiet)
			end
			table.sort(v)
			local mean = sum / #v
			print(string.format("LOUD %s len %.1f mean %.1f dBFS %.1f p95 %.1f silence %.1fs", name, len, mean, 20 * math.log10(math.max(mean, 0.001)) - 59, v[math.ceil(#v * 0.95)], worst * 0.05))
		else
			print("LOUD", name, "NOT LOADED")
		end
		s:Destroy()
		left -= 1
		if left == 0 then
			group:Destroy()
			print("LOUD done")
		end
	end)
end
