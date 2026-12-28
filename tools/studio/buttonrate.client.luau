--!nocheck
-- The buttons' Studio check, on the player's screen (built by buttonratebuild.py). Move the mouse
-- over a button, press it, let go and move off: about half a second after it's still again this
-- prints how evenly the frames came and what changed size on the way:
--   BUTTONRATE <button> fps, worst frame, frames over 20.5 ms, whole sizes its words were drawn at
--              (more than 1 = they jumped), widths its body was drawn at (the same)
-- Set on the player: BrGift = any new value opens the starter gift again and, once it has counted up,
-- asks for COLLECT to be pressed, printing how its coin, its number and the flying coins moved.
-- BrIdle = seconds, to time the screen as it is (the tutorial's pulse, shines).
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")

local function scaleOver(o)
	local s = 1
	while o and not o:IsA("LayerCollector") do
		local u = o:FindFirstChildOfClass("UIScale")
		s *= if u then u.Scale else 1
		o = o.Parent
	end
	return s
end
local function report(name, dts, words, widths)
	local sum, worst, late = 0, 0, 0
	for _, dt in dts do
		sum += dt
		worst = math.max(worst, dt)
		late += if dt > 0.0205 then 1 else 0
	end
	local w, b = 0, 0
	for _ in words do w += 1 end
	for _ in widths do b += 1 end
	print(string.format("BUTTONRATE %-16s fps %.1f  worst %.1f ms  late %d of %d  word sizes %d  body widths %d", name, #dts / sum, worst * 1000, late, #dts, w, b))
end

local live = {}
RunService.RenderStepped:Connect(function(dt)
	local at = game:GetService("UserInputService"):GetMouseLocation() - game:GetService("GuiService"):GetGuiInset()
	for _, o in gui:GetGuiObjectsAtPosition(at.X, at.Y) do
		if o:IsA("GuiButton") and o:GetAttribute("UIMotionBound") then
			local l = live[o] or { dts = {}, words = {}, widths = {} }
			l.last = os.clock()
			live[o] = l
			break
		end
	end
	for o, l in live do
		table.insert(l.dts, dt)
		l.widths[math.round(o.AbsoluteSize.X)] = true
		local t = if o:IsA("TextButton") and o.Text ~= "" then o else o:FindFirstChildWhichIsA("TextLabel", true)
		if t then
			l.words[math.floor(t.TextSize * scaleOver(t) + 0.001)] = true
		end
		if os.clock() - l.last > 0.5 or not o.Parent then
			live[o] = nil
			report(if t and t.Text ~= "" then string.sub(t.Text, 1, 16) else o.Name, l.dts, l.words, l.widths)
		end
	end
end)
player:GetAttributeChangedSignal("BrIdle"):Connect(function()
	local dts, t = {}, 0
	while t < (player:GetAttribute("BrIdle") or 0) do
		local dt = RunService.RenderStepped:Wait()
		t += dt
		table.insert(dts, dt)
	end
	if #dts > 0 then
		report("idle", dts, {}, {})
	end
end)

-- The starter gift (client/Popups/FirstWelcome), its coins and its numbers.
player:GetAttributeChangedSignal("BrGift"):Connect(function()
	local client = player.PlayerScripts:WaitForChild("Client")
	local welcome = require(client.Popups.FirstWelcome)
	local ctx = _G.BrCtx
	local function watch(name, secs, look)
		local dts, t = {}, 0
		while t < secs do
			local dt = RunService.RenderStepped:Wait()
			t += dt
			table.insert(dts, dt)
			look(t)
		end
		report(name, dts, {}, {})
	end
	-- A centred number is held to its final place while it counts (client/Glide): its margin's share.
	local probe = Instance.new("TextLabel")
	probe.Size, probe.Text, probe.TextSize, probe.Parent = UDim2.fromOffset(200, 40), "0", 30, ctx.gui
	require(client.Glide).hold(probe, "2,500")
	local pad = probe:FindFirstChild("CountHold")
	print("COINRATE number's margin", if pad then string.format("%.3f", pad.PaddingLeft.Scale) else "NONE")
	probe:Destroy()
	local closed = false
	task.spawn(function()
		welcome.show(ctx, function() closed = true end)
	end)
	local popup = ctx.gui:WaitForChild("Popup", 5)
	local coin = popup:FindFirstChild("CoinHolder", true):FindFirstChildWhichIsA("GuiObject")
	local amount = popup:FindFirstChild("Amount", true)
	local face = amount:FindFirstChild("Face") or amount
	local texts, n = {}, 0
	watch("gift opening", 1.7, function()
		if not texts[face.Text] then
			texts[face.Text] = true
			n += 1
		end
	end)
	print("COINRATE numbers shown while counting", n, "ends on", face.Text)
	local still, moved, most, last = 0, 0, 0, coin.AbsolutePosition.Y
	watch("gift coin", 4, function()
		local y = coin.AbsolutePosition.Y
		local d = math.abs(y - last)
		last = y
		if d < 0.0001 then still += 1 else moved += 1 end
		most = math.max(most, d)
	end)
	print(string.format("COINRATE big coin: %d frames moved, %d still, largest step %.2f px", moved, still, most))
	local at = {}
	local worst, back = 0, 0
	print("COINRATE press COLLECT now")
	local t0 = os.clock()
	while not closed and os.clock() - t0 < 60 do
		RunService.RenderStepped:Wait()
	end
	local layer = ctx.gui.Parent
	watch("coins flying", 1.4, function()
		for _, o in layer:GetChildren() do
			if o.Name == "Fly" and o.Visible and o:IsA("ImageLabel") then
				local p = o.AbsolutePosition
				local q = at[o]
				if q then
					local v = p - q.p
					worst = math.max(worst, v.Magnitude)
					if q.v and v.Magnitude < 0.05 then back += 1 end
					at[o] = { p = p, v = v }
				else
					at[o] = { p = p }
				end
			end
		end
	end)
	print(string.format("COINRATE flying coins: largest step %.1f px, frames stood still %d", worst, back))
end)
print("BUTTONRATE ready")
