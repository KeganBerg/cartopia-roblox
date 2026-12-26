--!nocheck
-- Client attribute StormLab = "layers" | "wreck": measures, then answers in client attribute StormLabOut
-- (and prints it, starting STORMLAB). Stand by the storm first (server: StormCmd "storm 5 60", then "near 90").
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Lighting = game:GetService("Lighting")
local R = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Storms"))
local lab = { storm = 0, wreck = 0, chase = 0, flying = 0 }
_G.STORMLAB = lab
local frozen = nil
RunService:BindToRenderStep("StormLabTime", 1, function()
	if frozen then workspace:SetAttribute("StormShift", frozen - workspace:GetServerTimeNow()) end
end)
local function st(n) local ok, v = pcall(function() return Stats[n] end) return if ok and type(v) == "number" then v else 0 end
local function r2(x) return math.floor(x * 100 + 0.5) / 100 end
local function sample(name, secs)
	lab.storm, lab.wreck, lab.chase, lab.flying = 0, 0, 0, 0
	local t0, last = os.clock(), os.clock()
	local d, cpu, gpu, hb, draws, tris, shadow, n = {}, 0, 0, 0, 0, 0, 0, 0
	while os.clock() - t0 < secs do
		RunService.RenderStepped:Wait()
		local t = os.clock()
		table.insert(d, (t - last) * 1000); last = t; n += 1
		cpu += st("RenderCPUFrameTime"); gpu += st("RenderGPUFrameTime"); hb += st("HeartbeatTime")
		draws += st("SceneDrawcallCount"); tris += st("SceneTriangleCount"); shadow += st("ShadowsDrawcallCount")
	end
	table.sort(d)
	return { name = name, fps = r2(n / (os.clock() - t0)), p95 = r2(d[math.max(1, math.floor(#d * 0.95))]), worst = r2(d[#d]),
		cpu = r2(cpu / n * 1000), gpu = r2(gpu / n * 1000), hb = r2(hb / n * 1000), draws = math.floor(draws / n), tris = math.floor(tris / n), shadow = math.floor(shadow / n),
		stormMs = r2(lab.storm / n * 1000), wreckMs = r2(lab.wreck / n * 1000), chaseMs = r2(lab.chase / n * 1000), flying = lab.flying }
end
local away = {}
local function off(test)
	local f = workspace:FindFirstChild("Storm")
	for _, d in f:GetDescendants() do
		if (d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Decal")) and test(d.Name, d.Parent.Name, d) then
			table.insert(away, { d, d.Parent }); d.Parent = nil
		end
	end
end
local function back() for _, a in away do a[1].Parent = a[2] end table.clear(away) lab.noWreck, lab.noChase = nil, nil
	for _, d in workspace.Storm:GetChildren() do if d.Name == "Debris" then d.LocalTransparencyModifier = 0 end end end
local STEPS = {
	{ "rain round you", function(n, p) return p == "StormRain" end },
	{ "dust+litter", function(n, p) return p == "Dust" end },
	{ "funnel puffs", function(n, p) return string.sub(p, 1, 4) == "Ring" end },
	{ "wall cloud", function(n, p) return p == "WallCloud" end },
	{ "mist", function(n, p) return p == "Mist" end },
	{ "rim", function(n, p) return p == "Rim" end },
	{ "cloud underside", function(n, p) return p == "Under" end },
	{ "cloud banks", function(n) return n == "Bank" end },
	{ "rain curtains", function(n) return n == "RainShaft" end },
	{ "funnel beams", function(n) return string.sub(n, 1, 6) == "Funnel" end },
	{ "lightning", function(n) return string.sub(n, 1, 4) == "Bolt" end },
}
local out = {}
local function hit()
	local s = R.at(workspace:GetServerTimeNow() + (workspace:GetAttribute("StormShift") or 0)).storm
	local t = s.touch + 100
	for _, h in R.farmHits(s.i) do if h.t > s.touch + 20 and h.t < s.lift - 20 then t = h.t break end end
	return s, t
end
local HTTP = game:GetService("HttpService")
local function say(row) table.insert(out, row) print("STORMLAB " .. HTTP:JSONEncode(row)) end
local function layers()
	local _, t = hit()
	frozen = t + 15
	for _, cam in { "120 8 45", "300 10 90", "800 10 150" } do
		workspace:SetAttribute("StormCam", cam)
		back()
		task.wait(14)
		say(sample(cam .. " | everything", 4))
		for _, s in STEPS do off(s[2]) task.wait(0.6) say(sample("- " .. s[1], 2.5)) end
		for _, d in workspace.Storm:GetChildren() do if d.Name == "Debris" then d.LocalTransparencyModifier = 1 end end
		task.wait(0.6) say(sample("- debris", 2.5))
		lab.noWreck = true task.wait(0.6) say(sample("- wreck script", 2.5))
		lab.noChase = true task.wait(0.6) say(sample("- chase script", 2.5))
		say(sample("nothing left", 2.5))
	end
	back()
	-- The same spot with no storm on at all.
	frozen = nil
	workspace:SetAttribute("StormShift", R.at(t).storm.ends + 60 - workspace:GetServerTimeNow())
	workspace:SetAttribute("StormCam", "300 10 90")
	task.wait(6) say(sample("calm, no storm", 3))
end
local function wreck()
	local _, t = hit()
	workspace:SetAttribute("StormCam", "200 14 40")
	for _, m in { "warm up", "everything", "no wreckage", "no storm picture", "wreckage only (no picture, no chase)", "everything again" } do
		back()
		if m == "no wreckage" then lab.noWreck = true end
		frozen = t - 14
		task.wait(8)
		if m == "no storm picture" or string.find(m, "only") then off(function() return true end) end
		if string.find(m, "only") then lab.noChase = true end
		frozen = nil
		workspace:SetAttribute("StormShift", t - 14 - workspace:GetServerTimeNow())
		for i = 1, 7 do say(sample(m .. " | " .. (-14 + (i - 1) * 5) .. " s", 5)) end
	end
	back()
end
local busy = false
workspace:GetAttributeChangedSignal("StormLab"):Connect(function()
	local w = workspace:GetAttribute("StormLab")
	if busy or not w or w == "" then return end
	busy = true
	table.clear(out)
	workspace:SetAttribute("StormLabOut", "running")
	local ok, err = pcall(if w == "wreck" then wreck else layers)
	frozen = nil
	workspace:SetAttribute("StormCam", "")
	if not ok then say({ name = "ERROR " .. tostring(err) }) end
	workspace:SetAttribute("StormLabOut", HTTP:JSONEncode(out))
	busy = false
	workspace:SetAttribute("StormLab", "")
end)
