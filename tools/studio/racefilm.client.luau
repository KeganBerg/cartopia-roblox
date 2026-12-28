--!nocheck
-- The Race menu films' Studio check, on the player's screen (built by racefilmbuild.py). It runs by
-- itself once the town's up, and prints RACEFILM lines, "RACEFILM done" last:
--   how long each card's film took to come, how many parts it has, what each slow frame was, and how
--   evenly frames come with the menu shut and with six, three, one and none of the films playing,
--   for both sets of films.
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
local bare = false
function RaceFilm.show(s, t, o)
	return show(s, player:GetAttribute("RfHold") or t, o)
end
function RaceFilm.put(parent, id, o)
	if bare then
		return
	end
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
	local n, when = 0, 0
	while n < 6 and os.clock() - t0 < (if bare then 4 else 45) do
		local dt = RunService.RenderStepped:Wait()
		if dt > worst then
			worst, when = dt, os.clock() - t0
		end
		if dt > 0.09 then
			print(string.format("RACEFILM %s: a %.0f ms frame at %.2f s", what, dt * 1000, os.clock() - t0))
		end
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
	print(string.format("RACEFILM %s: %d of 6 in, worst frame while building %.0f ms at %.2f s", what, n, worst * 1000, when))
end
local function run()
	clear()
	pcall(Hud.close)
	task.wait(2)
	measure("menu shut", 5)
	-- (The menu with no films at all first: what of the opening hitch is its own.)
	bare = true
	open("bare")
	bare = false
	-- (Each card's two films, one set then the other. Studio itself slows down as it runs, so the
	-- shut menu is measured again right beside each of them.)
	for _, set in { "set 1", "set 2" } do
		pcall(Hud.close)
		task.wait(1)
		measure(set .. " menu shut", 4)
		open(set)
		task.wait(1)
		for _, n in { 6, 0, 3, 1, 6, 0 } do
			RaceFilm.force = n
			task.wait(0.5)
			measure(`{set} {n} of 6 playing`, 4)
		end
		RaceFilm.force = nil
		pcall(Hud.close)
		task.wait(0.7)
		measure(set .. " shut again", 4)
	end
	open("last")
	RaceFilm.force = nil
	measure("left to itself", 12)
	print(string.format("RACEFILM plays %d at once, pace %.1f ms, usual %.1f ms", (RaceFilm.pace()), select(2, RaceFilm.pace()) * 1000, select(3, RaceFilm.pace()) * 1000))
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
