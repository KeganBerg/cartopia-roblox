--!nocheck
-- The buttons' Studio check, on the player's screen (built by buttonratebuild.py). Move the mouse
-- over a button, press it, let go and move off: about half a second after it's still again this
-- prints how evenly the frames came and what changed size on the way:
--   BUTTONRATE <button> fps, worst frame, frames over 20.5 ms, whole sizes its words were drawn at
--              (more than 1 = they jumped), widths its body was drawn at (the same)
-- Set on the player: BrIdle = seconds, to time the screen as it is (the tutorial's pulse, shines).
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
print("BUTTONRATE ready")
