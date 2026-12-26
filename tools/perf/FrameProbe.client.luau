-- Test builds only: see tools/perf/frameprobe.py, which copies this into src/first.
local RunService = game:GetService("RunService")
local LONG = 0.05
local spent = require(script.Parent:WaitForChild("FrameProbeLib")) :: { [string]: number }
local start = os.clock()
local last = start
RunService.PreRender:Connect(function()
	local now = os.clock()
	if now - last > LONG and now - start < 60 then
		local rows = {}
		local sum = 0
		for name, s in spent do
			sum += s
			table.insert(rows, { name = name, s = s })
		end
		table.sort(rows, function(a, b)
			return a.s > b.s
		end)
		local words = {}
		for i = 1, math.min(14, #rows) do
			if rows[i].s >= 0.002 then
				table.insert(words, string.format("%s %.0f", rows[i].name, rows[i].s * 1000))
			end
		end
		print(string.format("[FrameProbe] t %.2f frame %.0f ms, scripts %.0f: %s", last - start, (now - last) * 1000, sum * 1000, table.concat(words, ", ")))
	end
	last = now
	table.clear(spent)
	_G.PTframe += 1
end)
