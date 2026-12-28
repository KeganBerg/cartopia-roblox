--!nocheck
-- The Race menu films' Studio check, on the player's screen (built by racefilmbuild.py). It runs by
-- itself once the town's up, and prints RACEFILM lines, "RACEFILM done" last:
--   how long each card's film took to come, how many parts it has, and how evenly frames come with
--   the menu shut, open (all six playing) and as a phone plays it (one at a time).
-- Then the menu stays open. Player attributes: RfHold = seconds holds every film there (nil lets
-- them run), RfVenue = "desert" shows RACE NOW and THIS WEEK there, RfAgain = anything runs it again.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end
local player = game:GetService("Players").LocalPlayer
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local gui = player:WaitForChild("PlayerGui")

local badge = Instance.new("ScreenGui")
badge.Name, badge.DisplayOrder, badge.ResetOnSpawn = "TestBuild", 9999, false
local label = Instance.new("TextLabel")
label.Text, label.TextSize, label.Font = "TEST BUILD", 18, Enum.Font.GothamBold
label.Size, label.AnchorPoint, label.Position = UDim2.fromOffset(130, 26), Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1)
label.BackgroundColor3, label.TextColor3 = Color3.fromRGB(200, 30, 40), Color3.new(1, 1, 1)
label.Parent = badge
badge.Parent = gui

local RaceFilm = require(Client:WaitForChild("RaceFilm"))
local Hud = require(Client:WaitForChild("Hud"))

local show, put = RaceFilm.show, RaceFilm.put
function RaceFilm.show(s, t, o)
	return show(s, player:GetAttribute("RfHold") or t, o)
end
function RaceFilm.put(parent, id, o)
	local v = player:GetAttribute("RfVenue")
	if v and (id == "next" or id == "week") then
		o.venue = v
	end
	return put(parent, id, o)
end

local function clear()
	for _, d in gui:GetDescendants() do
		if (d.Name == "Popup" or d.Name == "Tutorial" or d.Name == "FlashWarning") and d:IsA("GuiObject") and d.Visible then
			d.Visible = false
			print("RACEFILM hid " .. d:GetFullName())
		end
	end
end
local function measure(what, long)
	local dts, sum, late = {}, 0, 0
	while sum < long do
		local dt = RunService.RenderStepped:Wait()
		table.insert(dts, dt)
		sum += dt
		late += if dt > 0.0205 then 1 else 0
	end
	table.sort(dts)
	print(string.format("RACEFILM %-22s fps %.1f  p99 %.1f ms  worst %.1f ms  late %d of %d", what, #dts / sum, dts[math.floor(#dts * 0.99)] * 1000, dts[#dts] * 1000, late, #dts))
end
local function films()
	local out = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("ViewportFrame") and d:GetAttribute("Film") then
			table.insert(out, d)
		end
	end
	return out
end
local function open(what)
	pcall(Hud.close)
	task.wait(1)
	clear()
	local t0, worst, seen = os.clock(), 0, {}
	local ok, err = pcall(Hud.open, "race", "hub")
	if not ok then
		print("RACEFILM couldn't open: " .. tostring(err))
		return
	end
	local n = 0
	while n < 6 and os.clock() - t0 < 45 do
		worst = math.max(worst, RunService.RenderStepped:Wait())
		for _, v in films() do
			local id = v:GetAttribute("Film")
			local w = v:FindFirstChildOfClass("WorldModel")
			if w and not seen[id] then
				seen[id] = true
				n += 1
				local parts = 0
				for _, d in w:GetDescendants() do
					parts += if d:IsA("BasePart") then 1 else 0
				end
				print(string.format("RACEFILM %s %s in at %.1f s, %d parts, picture %dx%d", what, id, os.clock() - t0, parts, v.AbsoluteSize.X, v.AbsoluteSize.Y))
			end
		end
	end
	print(string.format("RACEFILM %s: %d of 6 in, worst frame while building %.0f ms", what, n, worst * 1000))
end
local function run()
	clear()
	pcall(Hud.close)
	task.wait(2)
	measure("menu shut", 8)
	open("laptop")
	task.wait(2)
	measure("all six playing", 14)
	open("again")
	workspace:SetAttribute("DetailTest", "phone")
	open("phone")
	task.wait(2)
	measure("one at a time", 10)
	workspace:SetAttribute("DetailTest", nil)
	open("last")
	print("RACEFILM done")
end
player:GetAttributeChangedSignal("RfAgain"):Connect(run)
player:GetAttributeChangedSignal("RfVenue"):Connect(function()
	open("venue")
end)

local from = os.clock()
repeat
	task.wait(1)
until (Hud.open and player:GetAttribute("NeedsPlot") ~= true and gui:FindFirstChild("Loading") == nil) or os.clock() - from > 120
task.wait(8)
print("RACEFILM ready")
run()
