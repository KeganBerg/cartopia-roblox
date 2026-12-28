-- Studio, EDIT mode. How loud the candidate sounds are, and whether they load.
-- dBFS is about 20*log10(mean PlaybackLoudness) - 59. Prints mean, 95th percentile, longest silence.
local IDS = { quartet = 1843536527, gymnopedie = 1837474061, blastoff = 9125975455, shuttle = 9125945407 }
for name, id in IDS do
	local s = Instance.new("Sound") s.SoundId = "rbxassetid://" .. id s.Volume = 1 s.Parent = workspace
	local t0 = os.clock()
	while not s.IsLoaded and os.clock() - t0 < 10 do task.wait(.1) end
	if not s.IsLoaded then print("LOUD", name, "NOT LOADED") s:Destroy() continue end
	local v = {}
	local len = s.TimeLength
	local spots = if len < 40 then { 0 } else { 2, len * .3, len * .6, len - 14 }
	for _, at in spots do
		s.TimePosition = at s:Play()
		local t = os.clock()
		while os.clock() - t < (if len < 40 then math.min(len - .2, 12) else 8) do table.insert(v, s.PlaybackLoudness) task.wait(.05) end
		s:Stop()
	end
	local sum, quiet, worst = 0, 0, 0
	for _, x in v do sum += x if x < 2 then quiet += 1 worst = math.max(worst, quiet) else quiet = 0 end end
	table.sort(v)
	local mean = sum / #v
	print(string.format("LOUD %s len %.1f mean %.1f dBFS %.1f p95 %.1f silence %.1fs", name, len, mean, 20 * math.log10(math.max(mean, .001)) - 59, v[math.ceil(#v * .95)], worst * .05))
	s:Destroy()
end
print("LOUD done")
