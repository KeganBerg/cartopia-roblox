--!nocheck
-- The prize cards' Studio check, on the player's screen (built by cardratebuild.py): shows every
-- secret's moving card twice, with the scene code the build was given as "old" and with the new one,
-- and prints how evenly the frames come. Set on the player:
--   CrGo    "id id ..." : measures those cards ("all" for every one with a scene)
--   CrShow  "old id" or "new id" : puts that card up and leaves it ("" takes it down)
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local ALL = "station13 skyclimb cata4 stoneserpent past55 clifflab"

local up = {}
local function down()
	for _, d in up do
		d:Destroy()
	end
	table.clear(up)
end
local function show(which, id)
	down()
	workspace:SetAttribute("OldCards", which == "old")
	local root = player.PlayerGui:FindFirstChild("Root", true)
	local conn = root.ChildAdded:Connect(function(d)
		table.insert(up, d)
	end)
	require(Client.Popups.SecretPrize).show({ gui = root, open = function() end, toast = function() end }, id, false, 12, function() end)
	conn:Disconnect()
end

local function measure(which, id)
	_G.CardWork = 0
	show(which, id)
	local dts, first, t = {}, 0, 0
	while t < 8 do
		local dt = RunService.RenderStepped:Wait()
		t += dt
		if t < 2 then
			first = math.max(first, dt)
			_G.CardWork = 0
		else
			table.insert(dts, dt)
		end
	end
	local work = _G.CardWork / #dts * 1000
	local sum, late = 0, 0
	for _, dt in dts do
		sum += dt
		late += if dt > 0.0205 then 1 else 0
	end
	table.sort(dts)
	print(string.format("CARDRATE %s %-12s fps %.1f  p99 %.1f ms  worst %.1f ms  late %d of %d  opening worst %.1f ms  script %.2f ms", which, id, #dts / sum, dts[math.floor(#dts * 0.99)] * 1000, dts[#dts] * 1000, late, #dts, first * 1000, work))
	down()
	task.wait(0.5)
end

player:GetAttributeChangedSignal("CrGo"):Connect(function()
	local ids = player:GetAttribute("CrGo")
	for id in string.gmatch(if ids == "all" then ALL else ids or "", "%S+") do
		for _, which in { "old", "new" } do
			local ok, err = pcall(measure, which, id)
			if not ok then
				print("CARDRATE failed", which, id, err)
			end
		end
	end
	print("CARDRATE done")
end)
player:GetAttributeChangedSignal("CrShow"):Connect(function()
	local which, id = string.match(player:GetAttribute("CrShow") or "", "(%S+) (%S+)")
	if which then
		show(which, id)
	else
		down()
	end
end)
print("CARDRATE ready")
