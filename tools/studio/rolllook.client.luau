--!nocheck
-- The Lucky Roll celebration held still for pictures (built by rollshowbuild.py --look). Set the
-- attribute RollLook on Workspace to "level,seconds" (seconds from the landing: "5,-3" is three
-- before it) and the screen shows that moment; it prints "ROLLLOOK shown 5,-3" once it's there.
-- "off" clears it.
if not game:GetService("RunService"):IsStudio() then
	return
end
local player = game:GetService("Players").LocalPlayer
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local X = { 40, 450, 4200, 52000, 380000, 4500000, 38000000, 1200000000 }
local COLORS = { "#3cc85a", "#3cc85a", "#2f8bff", "#a64dff", "#ff3d7f", "#ff3d7f", "#7df9ff", "#c9a2ff" }
player:WaitForChild("PlayerGui")
local root = nil
while not root do
	task.wait(1)
	root = player.PlayerGui:FindFirstChild("Root", true)
end
local PackOpen = require(Client.Popups.PackOpen)
local RollShow = require(Client.Popups.RollShow)
do
	local g = Instance.new("ScreenGui")
	g.Name, g.DisplayOrder, g.IgnoreGuiInset, g.ResetOnSpawn = "TestBuild", 1000, true, false
	local l = Instance.new("TextLabel")
	l.Size, l.Position, l.AnchorPoint = UDim2.new(1, 0, 0, 56), UDim2.fromScale(0.5, 1), Vector2.new(0.5, 1)
	l.BackgroundColor3, l.BackgroundTransparency, l.TextColor3 = Color3.new(0, 0, 0), 0.25, Color3.new(1, 1, 1)
	l.Font, l.TextSize, l.Text = Enum.Font.LuckiestGuy, 44, "TEST BUILD"
	l.Parent = g
	g.Parent = player.PlayerGui
end
local gui, on = nil, nil
local function show()
	local want = workspace:GetAttribute("RollLook")
	local level, b = string.match(tostring(want), "^(%d),(-?[%d%.]+)$")
	level, b = tonumber(level), tonumber(b)
	if gui and level ~= on then
		gui:Destroy()
		gui, on = nil, nil
		task.wait(0.5)
	end
	if not level or not X[level] or not b then
		_G.RollHold = nil
		return
	end
	local land = PackOpen.T.shake + RollShow.charge(level)
	-- (Never past the landing's first seconds: the show would end.)
	local at = math.clamp(land + b, 0, land + 3)
	if not gui then
		-- (Held at the closed door first: the place is built in slices behind it, and a door that
		-- goes before it's ready shows the still room instead.)
		_G.RollHold = PackOpen.T.shake
		local color = Color3.fromHex(COLORS[level])
		gui = PackOpen.show({ gui = root, open = function() end, toast = function() end }, {
			head = RollShow.head(level),
			opener = "orb",
			button = "Keep rolling",
			charge = RollShow.charge(level),
			scene = RollShow.scene(level, X[level], color, level >= 7),
			burst = { rank = RollShow.rank(level), color = color, rainbow = level >= 7 },
			items = { { name = "Test prize", rank = RollShow.rank(level), color = color, tag = "TEST", chips = { `1 in {X[level]}` }, art = function() end } },
		}, function() end)
		on = level
		task.wait(5)
	end
	_G.RollHold = at
	task.wait(0.6)
	print("ROLLLOOK shown", want)
end
workspace:GetAttributeChangedSignal("RollLook"):Connect(show)
-- "RollTune" recolours the volcano while it's held: "lake's fire,crust's clearness,falls' middle",
-- such as "#ff5e10,0.2,#ff4a10", to pick a colour from pictures. Prints "ROLLLOOK tuned ...".
workspace:GetAttributeChangedSignal("RollTune"):Connect(function()
	local want = tostring(workspace:GetAttribute("RollTune"))
	local fire, clear, fall = string.match(want, "^(#%x+),([%d%.]+),(#%x+)$")
	if not fire then
		return
	end
	for _, d in workspace:GetDescendants() do
		if d.Name == "LakeFire" then
			d.Color = Color3.fromHex(fire)
		elseif d.Name == "LakeCrust" then
			d.Transparency = tonumber(clear)
		elseif d.Name == "Fall0" then
			d.Color = Color3.fromHex(fall)
		end
	end
	task.wait(0.4)
	print("ROLLLOOK tuned", want)
end)
print("ROLLLOOK ready")
