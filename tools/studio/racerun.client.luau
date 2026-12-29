--!nocheck
-- Real races by themselves, on the player's screen (built by racerunbuild.py from what's published):
-- the Race menu's films, the Daily Run's card, two drag races and a kart race to their results.
-- Each prints a RACERUN line and joins the list on the red TEST BUILD board, so a picture of the
-- window tells the whole result if the link to Studio drops. "RACERUN done" comes last.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local gui = player:WaitForChild("PlayerGui")

local badge = Instance.new("ScreenGui")
badge.Name, badge.DisplayOrder, badge.ResetOnSpawn = "TestBuild", 9999, false
local board = Instance.new("TextLabel")
board.Text, board.TextSize, board.Font = "TEST BUILD", 14, Enum.Font.GothamBold
board.AutomaticSize = Enum.AutomaticSize.XY
board.TextXAlignment = Enum.TextXAlignment.Left
board.AnchorPoint, board.Position = Vector2.new(0, 1), UDim2.new(0, 4, 1, -4)
board.BackgroundColor3, board.TextColor3 = Color3.fromRGB(200, 30, 40), Color3.new(1, 1, 1)
board.Parent = badge
badge.Parent = gui
local function say(ok, what)
	print(`RACERUN {if ok then "ok  " else "FAIL"} {what}`)
	board.Text ..= `\n{if ok then "ok" else "FAIL"}  {what}`
end

local errors = 0
game:GetService("LogService").MessageOut:Connect(function(text, kind)
	if kind == Enum.MessageType.MessageError then
		errors += 1
		if errors <= 6 then
			board.Text ..= `\nERROR {string.sub(text, 1, 110)}`
		end
	end
end)

local function clear()
	for _, d in gui:GetDescendants() do
		if (d.Name == "Popup" or d.Name == "Tutorial" or d.Name == "FlashWarning") and d:IsA("GuiObject") and d.Visible then
			d.Visible = false
		end
	end
end
-- Waits until `f` answers something, or `secs` have gone by.
local function till(secs, f)
	local t0 = os.clock()
	while os.clock() - t0 < secs do
		local v = f()
		if v then
			return v, os.clock() - t0
		end
		task.wait(0.1)
	end
	return nil, secs
end
local function raceScreen()
	local g = gui:FindFirstChild("Race")
	return g and g:FindFirstChild("RaceScreen")
end
local function fps(secs)
	local n, t = 0, 0
	while t < secs do
		t += RunService.RenderStepped:Wait()
		n += 1
	end
	return math.floor(n / t + 0.5)
end

local function films()
	require(Client.Hud).open("race", "hub")
	local function count()
		local n = 0
		for _, d in gui:GetDescendants() do
			if d:IsA("ViewportFrame") and d:GetAttribute("Film") and d:FindFirstChildOfClass("WorldModel") then
				n += 1
			end
		end
		return n
	end
	local all, took = till(45, function()
		return count() >= 6
	end)
	say(all ~= nil, string.format("Race menu: %d of 6 films in after %.0f s", count(), took))
	task.wait(5)
end
local function daily()
	local at = errors
	require(Client.Hud).open("race", "daily")
	task.wait(5)
	local n = 0
	for _, d in gui:GetDescendants() do
		if d:IsA("ViewportFrame") and d.Visible then
			n = math.max(n, #d:GetDescendants())
		end
	end
	say(errors == at and n > 20, `Daily Run page: {errors - at} errors, biggest scene {n} pieces`)
end

-- What stands over the lanes right now, the cars aside: each kind once, with its full name, size and
-- place up the strip, so a thing seen floating in a picture can be traced to what made it.
local FROM = Vector3.new(-30000, 0, 0) -- DragStrip's ORIGIN
local seen = {}
local function overLanes()
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local at = d.Position - FROM
			if math.abs(at.X) < 15 and at.Y > 0.4 and at.Y < 13 and at.Z > -60 and at.Z < 1100 and d.Size.Magnitude < 25 then
				local name = d:GetFullName()
				-- (A racer's own part only when it has come away from the car.)
				local car = name:find("RaceCars", 1, true) and d:FindFirstAncestorOfClass("Model")
				if not seen[name] and not (car and (d.Position - car:GetPivot().Position).Magnitude < 18) then
					seen[name] = true
					print(string.format("RACERUN over the road: %s %s size %.1f %.1f %.1f at %.0f %.1f %.0f #%s", d.ClassName, name, d.Size.X, d.Size.Y, d.Size.Z, at.X, at.Y, at.Z, d.Color:ToHex()))
				end
			end
		end
	end
end

local function drag(mode, which)
	local Remote, DragStrip, Builder = require(Client.Remote), require(Client.DragStrip), require(RS.Shared.Models.Builder)
	local store = require(RS.Shared.Game.store)
	-- (Quick, campaign and rival races are laps now: the Daily Run and paint rivals still use a strip.)
	local ok, res = Remote.race("start", { mode = mode, which = which })
	if not ok then
		say(false, `{mode} drag race didn't start: {res}`)
		return
	end
	if res.lap then
		say(false, `{mode} is a lap race, not a drag race`)
		return
	end
	local id = res.venue and res.venue.id or "main"
	local closed = false
	local t0 = os.clock()
	local good, err = pcall(DragStrip.run, Hud_ctx(), res, res.car or store.useGame.getState().cars[1], function()
		closed = true
	end)
	if not good then
		say(false, `{mode} drag race at {id}: {err}`)
		return
	end
	local built = os.clock() - t0
	local scene = Builder.build(`race:scene-{id}`)
	local new = scene ~= nil and not scene:GetAttribute("Partial")
	local world = workspace:FindFirstChild("DragStrip")
	local shown = world and world:FindFirstChild("Scene")
	local same = new and shown and #shown:GetChildren() == #scene:GetChildren()
	-- The driver's hands: hold for the launch, then a tap a second and the boost.
	local hands, held, tap = DragStrip.hands, false, 0
	table.clear(seen)
	local looked = 0
	local result = till(60, function()
		if hands.gone() and os.clock() - looked > 1.5 then
			looked = os.clock()
			overLanes()
		end
		if not hands.gone() then
			hands.down()
			held = true
		elseif held then
			hands.up()
			held = false
		elseif os.clock() - tap > 1.1 then
			tap = os.clock()
			hands.down()
			hands.up()
			hands.boost()
		end
		local s = raceScreen()
		return s and s:FindFirstChild("Result", true)
	end)
	say(result ~= nil and same, string.format("%s drag race at %s: ready in %.1f s, new scenery %s, %s", mode, id, built, if same then "shown" else "NOT shown", if result then "result card up" else "no result card"))
	task.wait(4)
	pcall(hands.close)
	task.wait(1)
	return id
end

local function kart(track)
	local KartRun = require(Client.KartRun)
	KartRun.autopilot = true
	local at = errors
	local ok = KartRun.start(Hud_ctx(), "custom", { track = track, reverse = false, rules = { obstacles = false, blast = false, maxBoost = false } }, "hub")
	local world = till(12, function()
		return workspace:FindFirstChild("KartCircuit", true)
	end)
	task.wait(8)
	local art = world and world:FindFirstChild("Scenery")
	say(ok and art ~= nil, `kart circuit {track + 1}: new scenery {if art then "shown" else "NOT shown"}, {fps(3)} fps`)
	local card, took = till(130, function()
		local s = raceScreen()
		return s and s:FindFirstChild("Result", true)
	end)
	say(card ~= nil and errors == at, string.format("kart circuit %d: %s after %.0f s, %d errors", track + 1, if card then "win screen up" else "no win screen", took, errors - at))
	task.wait(6)
end

function Hud_ctx()
	return require(Client.Hud).ctx
end

till(120, function()
	local Hud = require(Client:WaitForChild("Hud"))
	return Hud.open and player:GetAttribute("NeedsPlot") ~= true and gui:FindFirstChild("Loading") == nil and player:GetAttribute("RrReady")
end)
task.wait(6)
clear()
-- The venues' shapes come after the town's: a race before then shows the plain strip.
local Builder = require(RS.Shared.Models.Builder)
local Race = require(RS.Shared.Models.RaceScenery)
local left = 0
local _, waited = till(120, function()
	left = 0
	local lib = RS:FindFirstChild("MeshLibrary")
	for name, list in Race.MODELS do
		if name:sub(1, 10) == "race:kart-" or name:sub(1, 11) == "race:scene-" then
			for _, p in list do
				if p[1] == "m" and not Builder.hasMesh(p[13]) and not (lib and lib:FindFirstChild(p[13])) then
					left += 1
				end
			end
		end
	end
	return left == 0
end)
say(left == 0, string.format("track shapes: %d missing after %.0f s", left, waited))
local first
local first
-- (The kart race comes last: its win screen is left with a tap.)
-- (ReplicatedStorage's RaceRunOnly = "main": just the Daily Run page and Main Street's strip.)
local steps = { films, daily, function()
	first = drag("daily", nil)
end, function()
	-- A paint rival somewhere else than today's Daily Run.
	drag("row", if first == "main" then "penny" else "sunny")
end, function()
	kart(2)
end }
if RS:GetAttribute("RaceRunOnly") == "main" then
	steps = { daily, function()
		drag("row", "sunny")
	end }
end
for _, step in steps do
	-- (Daily Rewards opens by itself on a new save.)
	pcall(require(Client.Hud).close)
	clear()
	local ok, err = pcall(step)
	if not ok then
		say(false, tostring(err))
	end
end
say(errors == 0, `{errors} script errors in all`)
print("RACERUN done")
board.Text ..= "\nDONE"
