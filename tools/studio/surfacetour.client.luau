--!nocheck
-- The surfaces' Studio check, on the player's screen (tools/studio/surfacebuild.py). Set these on
-- the player:
--   SfOn    false : every part back on Roblox's stock materials; true : the game's surfaces again
--   SfRate  seconds : after a 3 s wait, prints the frame rate over that long (mean, slowest 1%),
--           the memory pictures take, and how many parts wear a surface
--   SfSee   "i,j" : stands at Velora's crossing of its i-th and j-th streets and looks along the
--           shopfronts to the next one (add ",down" to look at the ground instead); "" gives the
--           camera back. Leave 1955 first.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local player = game:GetService("Players").LocalPlayer

local on = true
local wore = setmetatable({}, { __mode = "k" })
local function off(d)
	if d:IsA("BasePart") and string.sub(d.MaterialVariant, 1, 4) == "Surf" then
		wore[d] = d.MaterialVariant
		d.MaterialVariant = ""
	end
end
player:GetAttributeChangedSignal("SfOn"):Connect(function()
	on = player:GetAttribute("SfOn") ~= false
	if on then
		for d, v in wore do
			d.MaterialVariant = v
		end
		table.clear(wore)
	else
		for _, d in workspace:GetDescendants() do
			off(d)
		end
	end
	print("SURF", if on then "on" else "off")
end)
workspace.DescendantAdded:Connect(function(d)
	if not on then
		task.defer(off, d)
	end
end)

player:GetAttributeChangedSignal("SfRate"):Connect(function()
	local long = tonumber(player:GetAttribute("SfRate"))
	if not long then
		return
	end
	player:SetAttribute("SfRate", nil)
	task.wait(3)
	local times, from = {}, os.clock()
	while os.clock() - from < long do
		table.insert(times, RunService.RenderStepped:Wait())
	end
	table.sort(times)
	local sum = 0
	for _, t in times do
		sum += t
	end
	local worn = 0
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.MaterialVariant, 1, 4) == "Surf" then
			worn += 1
		end
	end
	local ok, mem = pcall(Stats.GetMemoryUsageMbForTag, Stats, Enum.DeveloperMemoryTag.GraphicsTexture)
	print(string.format("SURFRATE %s: %.1f fps, slowest 1%% %.1f fps, pictures %s MB, %d parts in surfaces", if on then "on" else "off", #times / sum, 1 / times[math.max(1, math.ceil(#times * 0.99))], if ok then string.format("%.0f", mem) else "?", worn))
end)
print("SURFTOUR ready")

local Metro = require(game:GetService("ReplicatedStorage").Shared.Metro)
local seeing: CFrame? = nil
player:GetAttributeChangedSignal("SfSee"):Connect(function()
	local asked = player:GetAttribute("SfSee") or ""
	local i, j, down = string.match(asked, "^(%d+),(%d+),?(%a*)")
	local u, v = Metro.U_LINES[tonumber(i) or 0], Metro.V_LINES[tonumber(j) or 0]
	local v2 = Metro.V_LINES[(tonumber(j) or 0) + 1]
	seeing = nil
	if not (u and v and v2) then
		return
	end
	local x, z = Metro.toWorld(u + 4, v + 40)
	local tx, tz = Metro.toWorld(u + 30, v2)
	local eye = Vector3.new(x, Metro.Y + 7, z)
	local to = Vector3.new(tx, Metro.Y + 9, tz)
	if down == "down" then
		to = eye + (to - eye).Unit * 14 - Vector3.new(0, 7, 0)
	end
	local character = player.Character
	if character then
		character:PivotTo(CFrame.new(eye - (to - eye).Unit * 10))
	end
	seeing = CFrame.lookAt(eye, to)
	print("SURF see", asked, eye)
end)
RunService:BindToRenderStep("SfSee", 5001, function()
	local cam = workspace.CurrentCamera
	if seeing and cam then
		cam.CFrame = seeing
		cam.Focus = seeing * CFrame.new(0, 0, -20)
	end
end)
