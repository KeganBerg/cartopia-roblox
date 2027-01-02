--!strict
-- The street race on the client (server/Trials keeps the time): the "waiting for drivers" card in
-- the start box, the 3-2-1-GO countdown, the checkpoint gates (client/RaceGates: only the next two,
-- drawn here, so the world carries no extra parts), the timer under the HUD's top middle, and the result
-- card with the race's places and the all-time best times. The Hub Grand Prix (server/HubRace)
-- uses the same events. The Downtown Half Mile's starter, crowd and finish confetti:
-- client/StreetMoments.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local TrialRoutes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrialRoutes")) :: any
local LapCount = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LapCount"))
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Juice = require(script.Parent.Juice)
local RouteGuide = require(script.Parent.RouteGuide)
local RaceGates = require(script.Parent.RaceGates)
local Raceway = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Raceway")) :: any
local RaceLock = require(script.Parent.RaceLock)
local StreetMoments = require(script.Parent.StreetMoments) :: any

local Trials = {}

local WHY = {
	["false"] = "False start! Wait for GO before you drive off.",
	car = "Time trial stopped: you left your car.",
	lost = "Time trial stopped: follow the race gates.",
	warp = "Time trial stopped.",
	quit = "Time trial stopped.",
	time = "Race over: out of time.",
	alone = "Nobody from the other side made the grid. Race called off.",
}
-- The street race and the Hub Grand Prix (server/HubRace), with their own words.
local RACE_WHY = {
	["false"] = "You left the start before GO! Stop in the box to race again.",
	few = "The other driver left. Waiting for another...",
	car = "Out of the race: you left your car.",
	lost = "Out of the race: follow the race gates.",
	warp = "Out of the race.",
	quit = "You left the race.",
	time = "Race over: out of time.",
}
local PLACES = { "🥇 1st place!", "🥈 2nd place!", "🥉 3rd place!" }

local player = Players.LocalPlayer
local remote: RemoteEvent? = nil

-- The run in progress.
local route: any = nil
local points: { any } = {}
local street: any = nil -- the street race's moments round it (client/StreetMoments)
local nextIdx = 1
local startAt: number? = nil
local goAt: number? = nil
local lastCount = -1

-- On screen.
local timer: Frame? = nil
local timeLabel: TextLabel? = nil
local cpLabel: TextLabel? = nil
local big: TextLabel? = nil
local card: Frame? = nil
local rings: Folder? = nil -- (a ski run's gate marks)
local gates: { [number]: Model } = {} -- the race gates up now, by checkpoint

local function root(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function safe(fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("Trials:", err)
	end
end

-- Out of the race (the timer's X, or LEAVE RACE, client/GetIn): the server stops it and says why.
local function quit()
	if remote then
		remote:FireServer("quit")
	end
end

-- Keeps the traffic off a race's roads while it's on (client/WorldLife), from `from` through its
-- checkpoints; nil: back to normal. (client/StoryRace's drift duels too.)
function Trials.clearRoads(from: Vector3?, at: { any }?)
	safe(function()
		local line: { Vector3 }? = nil
		if from and at then
			local list = { from }
			for _, p in at do
				table.insert(list, Vector3.new(p[1], p[2] or from.Y, p[3]))
			end
			line = list
		end
		(require(script.Parent.WorldLife) :: any).clearCourse(line)
	end)
end

-- ---------- The rings ----------

local function clearGates()
	for i, g in gates do
		g:Destroy()
		gates[i] = nil
	end
end

local function clearRings()
	if rings then
		rings:Destroy()
		rings = nil
	end
end

-- A ski run's next gate (client/SkiRuns: route.gates; each point's 6th number is half the way
-- through it): a glowing post inside each of its poles and its number over it. Its own poles and
-- flags stand on the snow already (shared/SnowSlopes).
local function gateMark(parent: Instance, p: any, color: Color3, faint: boolean, text: string)
	local half = p[6]
	local dx, dz = p[4], p[5]
	for _, e in { -1, 1 } do
		local at = Vector3.new(p[1] - dz * e * half, p[2], p[3] + dx * e * half)
		local post = Instance.new("Part")
		post.Name = "GateMark"
		post.Shape = Enum.PartType.Cylinder
		post.Anchored = true
		post.CanCollide = false
		post.CanQuery = false
		post.CanTouch = false
		post.CastShadow = false
		post.Material = Enum.Material.Neon
		post.Color = color
		post.Transparency = if faint then 0.7 else 0.1
		post.Size = Vector3.new(11, 0.5, 0.5)
		post.CFrame = CFrame.new(at + Vector3.new(0, 5, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		post.Parent = parent
	end
	if not faint then
		local mid = Instance.new("Part")
		mid.Name = "GateLabel"
		mid.Anchored = true
		mid.CanCollide = false
		mid.CanQuery = false
		mid.CanTouch = false
		mid.Transparency = 1
		mid.Size = Vector3.new(1, 1, 1)
		mid.CFrame = CFrame.new(p[1], p[2] + 13, p[3])
		local b = Instance.new("BillboardGui")
		b.Size = UDim2.fromOffset(160, 44)
		b.MaxDistance = 700
		b.LightInfluence = 0
		b.AlwaysOnTop = true
		Ui.text({ Text = text, TextSize = 30, Size = UDim2.fromScale(1, 1), TextColor3 = color, Stroke = 2.5, StrokeColor = Ui.LINE, Parent = b })
		b.Parent = mid
		mid.Parent = parent
	end
end

-- Checkpoint i's gate: its number on the banner, or FINISH. None (nil) where the race has its own:
-- a track's laps (its lines, kerbs and gantry), the finish arch of a race that has one built (the
-- street race's, server/TrialGates; route.arched: Mango Key's, the Badlands' and Snowcrest's, which
-- a loop's laps cross too), or in the Hollow Peak Tunnel, too low for one.
local function raceGate(i: number): Model?
	local n = #points
	if route.laps and route.laps > 1 then
		return nil
	end
	local laps = route.loop
	local home = i == n or (laps and laps > 1 and i % (n // laps) == 0)
	if home and (route.arched or TrialRoutes.get(route.id)) then
		return nil
	end
	if RaceGates.tunnel(points[i]) then
		return nil
	end
	local label = if i == n then "FINISH" else `{i}/{n - 1}`
	if laps and laps > 1 then
		label = "" -- (Round and round: the bar says which lap.)
	end
	return RaceGates.build(workspace, RaceGates.spot(points[i], route.half), Color3.fromHex(route.color), label, i == n)
end

local function drawRings()
	clearRings()
	if not route or nextIdx > #points then
		return
	end
	if route.gates then
		local f = Instance.new("Folder")
		f.Name = "TrialRings"
		local c = Color3.fromHex(route.color)
		local n = #points
		gateMark(f, points[nextIdx], c, false, if nextIdx == n then "FINISH" else `{nextIdx}/{n - 1}`)
		if nextIdx < n then
			gateMark(f, points[nextIdx + 1], c, true, "")
		end
		f.Parent = workspace
		rings = f
		return
	end
	local n = #points
	for i in gates do
		if i > nextIdx + 1 then
			gates[i]:Destroy()
			gates[i] = nil
		end
	end
	for i = nextIdx, math.min(n, nextIdx + 1) do
		if not gates[i] then
			gates[i] = raceGate(i)
		end
	end
end

-- A checkpoint passed: its gate stands till you've driven out from under it.
local function passed(i: number)
	local g = gates[i]
	if g then
		gates[i] = nil
		task.delay(3, function()
			g:Destroy()
		end)
	end
end

-- ---------- The timer and countdown ----------

-- The top-centre stack makes room for the bar (client/RacewayHud, which needs this module).
local function stack()
	task.defer(function()
		pcall(function()
			(require(script.Parent.RacewayHud) :: any).layout()
		end)
	end)
end

local function hideTimer()
	if timer then
		timer:Destroy()
		timer, timeLabel, cpLabel = nil, nil, nil
		stack()
	end
end

-- The bar's size: the arrow's end, the words between, the map's end.
local BAR = { w = RouteGuide.LEFT + 176 + RouteGuide.RIGHT, h = 80, words = 176 }
local LINE = 17 -- the line under the time

-- What the line under the time says, always inside the bar.
local function say(text: string)
	if cpLabel then
		cpLabel.TextSize = Ui.fitSize(text, LINE, BAR.words - 8, 11, Ui.HEAVY_ENUM)
		Ui.setText(cpLabel, text)
	end
end

local function showTimer()
	hideTimer()
	local parent = root()
	if not parent or not route then
		return
	end
	-- (Nothing to drive to, the ice drift: just the time and its line.)
	local guided = #points > 0
	-- One slim bar at the top (client/RacewayHud stacks it): the arrow to the next gate, the time and
	-- the checkpoint, and the map. (client/RouteGuide fills its two ends.)
	local shadow, face = Ui.shadowed({
		Name = "TrialTimer",
		ZIndex = 40,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(if guided then BAR.w else BAR.words + 24, BAR.h),
		Parent = parent,
	}, { radius = 18, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
	Ui.gradient("#24345c", "#14213d").Parent = face
	local x = if guided then RouteGuide.LEFT else 12
	timeLabel = Ui.text({ Text = "0.00", TextSize = 36, Position = UDim2.fromOffset(x, 9), Size = UDim2.fromOffset(BAR.words, 40), Stroke = 2, Parent = face })
	cpLabel = Ui.text({ Text = "", TextSize = LINE, Body = true, Weight = "heavy", Position = UDim2.fromOffset(x, 49), Size = UDim2.fromOffset(BAR.words, 22), Parent = face })
	-- (No X on its corner: it sat over the card's edge. LEAVE RACE, client/GetIn, quits.)
	timer = shadow
	stack()
	-- The controls, the first time down a ski run (client/SkiRuns: where the route arrow would be).
	if route.hint then
		local w = Ui.textWidth(route.hint, 20) + 40
		local pill = Ui.text({ Name = "ControlsHint", Text = route.hint, TextSize = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(w, 40), BackgroundColor3 = Color3.fromHex("#1b2440"), BackgroundTransparency = 0.15, Parent = shadow })
		Ui.corner(20).Parent = pill
		task.delay(9, function()
			pill:Destroy()
		end)
	end
end

-- A ski gate just missed: the card's line says so until then.
local lateTill, lateBy = 0, 0

local setCp: () -> ()
setCp = function()
	if cpLabel then
		local late = os.clock() < lateTill
		cpLabel.TextColor3 = if late then Color3.fromHex("#ff8a80") else Ui.WHITE
		if late then
			say(`MISSED A GATE +{lateBy} s`)
			task.delay(1.65, setCp)
			return
		end
		-- (An ice race's own line, client/IslandRaces: lap and place, or the points so far.)
		local own = route and route.line and not goAt and route.line()
		if own then
			say(own)
			return
		end
		local n = #points
		local done = math.max(0, nextIdx - 1)
		local laps = route and route.laps
		if laps and laps > 1 then
			-- A race of laps (the raceway's Grand Prix): which lap, not which checkpoint.
			local lap = math.min(laps, math.floor(done * laps / n) + 1)
			say(if lap == laps then "🏁 FINAL LAP!" else `Lap {lap}/{laps}`)
			return
		end
		say(if nextIdx >= n then "Last stretch: FINISH!" elseif route and route.gates then `Gate {done}/{n - 1}` else `Checkpoint {done}/{n - 1}`)
	end
end

-- The 3-2-1-GO! numbers sit under the race's bar, never over it; anchored at the top, so the pop only
-- grows downward.
local BIG_TOP = 170

local function bigText(text: string, color: Color3?)
	local parent = root()
	if not parent then
		return
	end
	if big then
		big:Destroy()
	end
	local l = Ui.text({ Name = "TrialBig", Text = text, TextSize = 120, ZIndex = 45, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, BIG_TOP), Size = UDim2.fromOffset(600, 140), TextColor3 = color or Ui.WHITE, Stroke = 4, Shadow = 8, Parent = parent })
	local scale = Ui.new("UIScale", { Scale = 1.5, Parent = l })
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	big = l
	task.delay(0.9, function()
		if big == l then
			l:Destroy()
			big = nil
		end
	end)
end

local function toast(text: string)
	local parent = root()
	if not parent then
		return
	end
	local l = Ui.text({ Name = "TrialToast", Text = text, TextSize = 24, ZIndex = 45, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromOffset(700, 40), Stroke = 2.5, Shadow = 3, TextWrapped = true, Parent = parent })
	task.delay(3, function()
		l:Destroy()
	end)
end

-- ---------- Waiting in the start box ----------

local waitCard: Frame? = nil
local waitRoute: string? = nil

local function hideWait()
	if waitCard then
		waitCard:Destroy()
		waitCard = nil
	end
	waitRoute = nil
end

-- In the start box with too few drivers: a card under the HUD's top middle (where the timer goes
-- once the countdown starts) saying how many more are needed and what the race is.
local function showWait(e: any)
	local r = TrialRoutes.get(e.route)
	local parent = root()
	if not r or not parent then
		return
	end
	hideWait()
	local need = math.max(1, (e.need or r.need) - (e.have or 1))
	local shadow, face = Ui.shadowed({
		Name = "TrialWait",
		ZIndex = 40,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 136),
		Size = UDim2.fromOffset(320, 112),
		Parent = parent,
	}, { radius = 16, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
	Ui.gradient("#24345c", "#14213d").Parent = face
	Ui.text({ Text = `🏁 {string.upper(r.name)}`, TextSize = 15, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 18), TextColor3 = Color3.fromHex(r.color), Parent = face })
	Ui.text({ Text = if need == 1 then "WAITING FOR 1 DRIVER" else `WAITING FOR {need} DRIVERS`, TextSize = 26, Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 30), Stroke = 2, Shadow = 3, Parent = face })
	Ui.text({ Text = `{e.have or 1}/{e.need or r.need} in the start box`, TextSize = 16, Body = true, Weight = "heavy", Position = UDim2.fromOffset(8, 58), Size = UDim2.new(1, -16, 0, 20), TextColor3 = Color3.fromHex("#ffd23f"), Parent = face })
	local last = Ui.text({ Text = `Race them {r.miles} miles. Best times go on the board.`, TextSize = 14, Body = true, Weight = "heavy", Position = UDim2.fromOffset(8, 82), Size = UDim2.new(1, -16, 0, 20), TextColor3 = Color3.fromHex("#c6d7ee"), Parent = face })
	waitCard = shadow
	waitRoute = e.route
	-- Alone in the box: counts down to racing the clock instead.
	local soloAt = e.soloAt
	if type(soloAt) == "number" then
		task.spawn(function()
			while waitCard == shadow do
				local left = math.max(0, math.ceil(soloAt - workspace:GetServerTimeNow()))
				last.Text = `Or race the clock in {left}`
				task.wait(0.2)
			end
		end)
	end
end

-- Checkpoint i's done: on to the next one.
local function advance(i: number, late: boolean)
	for k = nextIdx, i do
		passed(k)
	end
	nextIdx = i + 1
	RouteGuide.next(nextIdx)
	setCp()
	drawRings()
	safe(function()
		if late then
			Sfx.error()
		else
			Sfx.coin()
		end
	end)
end

-- The server says which checkpoints count, but what it sees of a car can be seconds behind on a
-- slow connection, and the arrow then pointed back at ones already passed ("0/28", Kegan,
-- 2026-12-28). So where the race takes reports (route.pass, server/RacePasses) the car's own device
-- moves the arrow, the gates and the count on as it goes through one (route.radius: the server's own
-- reach, held to a little closer), or through the next after a wide corner, and tells the server
-- when. The finish is only reported: it's the server's to call.
local lastAt: Vector3? = nil
local watched = 0 -- the last checkpoint this device has seen itself through
local function watchGates()
	local reach, pass = route.radius, route.pass
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or not reach or not pass or not startAt then
		lastAt = nil
		return
	end
	local b = hrp.Position
	local a = lastAt or b
	lastAt = b
	local dx, dz = b.X - a.X, b.Z - a.Z
	local len2 = dx * dx + dz * dz
	if len2 > 100 * 100 then
		return
	end
	-- (On a track every one counts, and the finish only over its line: shared/LapCount.)
	local lines = route.lines
	for i = watched + 1, math.min(watched + (if lines then 1 else 2), #points) do
		local p = points[i]
		local f = if len2 < 1e-9 then 0 else math.clamp(((p[1] - a.X) * dx + (p[3] - a.Z) * dz) / len2, 0, 1)
		-- (The one after next only the way the course goes: it may come back down the same road.)
		local onward = i == watched + 1 or dx * p[4] + dz * p[5] > 0
		local through = onward and (a.X + dx * f - p[1]) ^ 2 + (a.Z + dz * f - p[3]) ^ 2 < (reach - 2) ^ 2
		if lines then
			local c = { x = p[1], z = p[3], dx = p[4], dz = p[5] }
			through = LapCount.crossed(a.X, a.Z, b.X, b.Z, c, LapCount.REACH) ~= nil or through and i < #points
		end
		if through then
			watched = i
			safe(function()
				pass(i, workspace:GetServerTimeNow())
			end)
			if i >= nextIdx and i < #points then
				advance(i, false)
			end
			return
		end
	end
end

local function stop()
	hideWait()
	lastAt, watched = nil, 0
	route, points, nextIdx, startAt, goAt, lastCount = nil, {}, 1, nil, nil, -1
	RaceLock.set("trial", nil)
	clearRings()
	clearGates()
	hideTimer()
	RouteGuide.hide()
	Trials.clearRoads(nil)
	if street then
		pcall(street.stop)
		street = nil
	end
end

-- ---------- The result card ----------

local function closeCard()
	if card then
		card:Destroy()
		card = nil
	end
end

local function boardColumn(parent: Instance, title: string, rows: { any }, x: number)
	Ui.text({ Text = title, TextSize = 17, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(196, 24), TextColor3 = Color3.fromHex("#ffd23f"), Stroke = 1.5, Parent = parent })
	if #rows == 0 then
		Ui.text({ Text = "No times yet", TextSize = 15, Body = true, Weight = "heavy", Position = UDim2.fromOffset(x, 30), Size = UDim2.fromOffset(196, 22), TextColor3 = Color3.fromHex("#c6d7ee"), Parent = parent })
	end
	for i, r in rows do
		if i > 5 then
			break
		end
		local y = 28 + (i - 1) * 26
		local row = Ui.new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(196, 24), BackgroundColor3 = Color3.fromHex("#ffd23f"), BackgroundTransparency = if r.me then 0.75 else 1, Parent = parent }, { Ui.corner(8) })
		Ui.text({ Text = `{r.place}. {r.name}`, TextSize = 15, Body = true, Weight = "heavy", Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -86, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
		Ui.text({ Text = TrialRoutes.format(r.ms), TextSize = 15, Body = true, Weight = "heavy", Position = UDim2.new(1, -80, 0, 0), Size = UDim2.new(0, 72, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
	end
end

local function showCard(e: any)
	closeCard()
	local parent = root()
	local r = TrialRoutes.get(e.route) or e.info
	if not parent or not r then
		return
	end
	local shadow, face = Ui.shadowed({
		Name = "TrialResult",
		ZIndex = 50,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(460, 372),
		Parent = parent,
	}, { radius = 22, stroke = 3, drop = 6, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#2a3d6b", "#14213d").Parent = face
	Ui.text({ Text = `{if e.race then "🏁" else "⏱"} {string.upper(r.name)}`, TextSize = 22, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 26), TextColor3 = Color3.fromHex(r.color), Stroke = 1.5, Parent = face })
	local head = Ui.text({ Text = TrialRoutes.format(e.ms), TextSize = 64, Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 68), Stroke = 3, Shadow = 5, Parent = face })
	-- (The street race with nobody else in it: a time, not a place.)
	local solo = e.race and e.of == 1 and TrialRoutes.get(e.route) ~= nil
	local line = if e.race and not solo
		then `{PLACES[e.place] or `#{e.place}`} ({e.place} of {e.of or e.place})`
		elseif e.first
		then "🎉 Your first time on this route!"
		elseif e.pb then "🎉 NEW PERSONAL BEST!"
		else `Your best: {TrialRoutes.format(e.best or e.ms)}  (+{TrialRoutes.format(e.ms - (e.best or e.ms))})`
	Ui.text({ Text = line, TextSize = 20, Position = UDim2.fromOffset(0, 112), Size = UDim2.new(1, 0, 0, 26), TextColor3 = if e.pb then Color3.fromHex("#7CFC6A") else Color3.fromHex("#c6d7ee"), Stroke = 1.5, Parent = face })
	if solo then
		if e.allPlace then
			Ui.text({ Text = `#{e.allPlace} of all time!`, TextSize = 16, Body = true, Weight = "heavy", Position = UDim2.fromOffset(0, 138), Size = UDim2.new(1, 0, 0, 20), TextColor3 = Color3.fromHex("#ffd23f"), Parent = face })
		end
	elseif e.race and e.allTime then
		Ui.text({ Text = if e.first then "🎉 Your first time on the board!" elseif e.pb then "🎉 NEW PERSONAL BEST!" else `Your best: {TrialRoutes.format(e.best or e.ms)}`, TextSize = 16, Body = true, Weight = "heavy", Position = UDim2.fromOffset(0, 138), Size = UDim2.new(1, 0, 0, 20), TextColor3 = Color3.fromHex("#ffd23f"), Parent = face })
	elseif e.race then
		Ui.text({ Text = if e.pb then "🎉 Your best time today!" else `Your best today: {TrialRoutes.format(e.best or e.ms)}`, TextSize = 16, Body = true, Weight = "heavy", Position = UDim2.fromOffset(0, 138), Size = UDim2.new(1, 0, 0, 20), TextColor3 = Color3.fromHex("#ffd23f"), Parent = face })
	elseif e.place then
		Ui.text({ Text = `#{e.place} of all time!`, TextSize = 16, Body = true, Weight = "heavy", Position = UDim2.fromOffset(0, 138), Size = UDim2.new(1, 0, 0, 20), TextColor3 = Color3.fromHex("#ffd23f"), Parent = face })
	end
	local boards = Ui.new("Frame", { Position = UDim2.fromOffset(24, 166), Size = UDim2.new(1, -48, 0, 160), BackgroundTransparency = 1, Parent = face })
	boardColumn(boards, if solo then "THIS RUN" elseif e.race then "THIS RACE" else "THIS SERVER", e.server or {}, 0)
	boardColumn(boards, if e.race and not e.allTime then "TODAY'S BEST" else "ALL TIME", e.all or {}, 216)
	Ui.buy({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(150, 40), Parent = face }, "OK", "green", closeCard)
	card = shadow
	Motion.pop(shadow)
	;(require(script.Parent.WinScreen) :: any).reveal(face, { head = { head } })
	local mine = shadow
	task.delay(20, function()
		if card == mine then
			closeCard()
		end
	end)
end

-- ---------- Events ----------

-- own: from this module's own remote (the street race and the Grand Prix), not another race's client.
local function onEvent(e: any, own: boolean?)
	if type(e) ~= "table" then
		return
	end
	if e.op == "wait" then
		if not route then
			closeCard()
			showWait(e)
		end
	elseif e.op == "unwait" then
		if waitRoute == e.route then
			hideWait()
		end
	elseif e.op == "count" then
		closeCard()
		stop()
		route = TrialRoutes.get(e.route)
		if not route and type(e.info) == "table" then
			-- A Hub Grand Prix race (server/HubRace): its look comes with it.
			-- (And the Phantom of the Highway's races, client/Phantom: its own way out.)
			route = { id = e.route, name = e.info.name, color = e.info.color, race = true, laps = e.info.laps, quit = e.info.quit, circuit = e.info.circuit, gates = e.info.gates, notes = e.info.notes, hint = e.info.hint, secs = e.info.secs, line = e.info.line, loop = e.info.loop, outline = e.info.outline, leg = e.info.leg, radius = e.info.radius, pass = e.info.pass, lines = e.info.lines, half = e.info.half, arched = e.info.arched }
		end
		if not route then
			return
		end
		if own then
			-- (Their servers take reports of the checkpoints driven through: watchGates.)
			route = setmetatable({
				radius = route.radius or TrialRoutes.RADIUS,
				pass = function(i: number, at: number)
					if remote then
						remote:FireServer("pass", i, at)
					end
				end,
			}, { __index = route })
		end
		points = e.points or {}
		goAt = e.goAt
		nextIdx, watched, lastAt = 1, 0, nil
		lateTill = 0
		-- In the race till it ends: no EXIT, LEAVE RACE instead (client/GetIn).
		RaceLock.set("trial", route.quit or quit)
		showTimer()
		setCp()
		drawRings()
		-- Where it goes: arrows on the road, the arrow to the next ring, the map.
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local first = points[1]
		local from = if hrp then hrp.CFrame.Position elseif first then Vector3.new(first[1], first[2], first[3]) else Vector3.zero
		if not route.gates then
			Trials.clearRoads(from, points)
		end
		-- (Laps of the raceway: its own lines and kerbs show the way, so no road arrows, and the
		-- map draws the lap once.)
		local laps = route.laps
		local opts = nil
		if laps and laps > 1 then
			-- The raceway's lap (or the Hub Circuit's), every 5th point of its centreline (a loop,
			-- ending at the line).
			local outline = {}
			local lapOf = if route.circuit == "hub" then require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HubCircuit")) :: any else Raceway
			for _, p in lapOf.outline(5) do
				table.insert(outline, Vector3.new(p[1], 0, p[2]))
			end
			table.insert(outline, outline[1])
			opts = { laps = laps, outline = outline }
		elseif route.gates then
			opts = { mapOnly = true, outline = e.info.outline }
		end
		if route.secs then
			opts = nil
		elseif route.loop then
			-- (Laps of the ice oval.)
			opts = { laps = route.loop, outline = route.outline }
		end
		if route.notes then
			opts = { noRoad = route.outline ~= nil, outline = route.outline }
		end
		if #points > 0 then
			RouteGuide.show(timer and timer:FindFirstChild("Face"), from, points, Color3.fromHex(route.color), opts)
		end
		-- The Downtown Half Mile's flag starter, crowd and finish confetti (a listed street race).
		if route.race and route.corners and TrialRoutes.get(route.id) then
			local ok, m = pcall(StreetMoments.start, route)
			if ok then
				street = m
			else
				warn("StreetMoments:", m)
			end
		end
	elseif e.op == "go" then
		startAt = e.startAt
		goAt = nil
		setCp()
		bigText("GO!", Color3.fromHex("#7CFC6A"))
		if street then
			pcall(street.go)
		end
		safe(function()
			Sfx.countdown(true)
		end)
	elseif e.op == "cp" then
		if not route then
			return
		end
		-- (A ski gate missed: its seconds go straight on the clock.)
		if e.late and startAt then
			startAt -= e.late
		end
		lateTill, lateBy = if e.late then os.clock() + 1.6 else 0, e.late or 0
		-- (Seen here first, watchGates: nothing more to show.)
		if e.i >= nextIdx then
			advance(e.i, e.late ~= nil)
		end
	elseif e.op == "done" then
		-- (Its confetti and crowd outlast the race a moment: they put themselves away.)
		local moments = street
		street = nil
		if moments then
			pcall(moments.finish, if type(e.place) == "number" then e.place else nil)
		end
		stop()
		showCard(e)
		safe(function()
			Sfx.win()
			Juice.confetti(nil, { count = 34 })
		end)
	elseif e.op == "stop" then
		-- (A race that shows its own ending: client/Phantom.)
		stop()
	elseif e.op == "cancel" then
		local race = route and route.race
		stop()
		toast((if race then RACE_WHY[e.why] else WHY[e.why]) or "Time trial stopped.")
		if e.why == "false" then
			safe(function()
				Sfx.error()
			end)
		end
	end
end

-- Whether a time trial or a Hub Grand Prix race is on for this player (client/HubEvents hides
-- its "stop in the box" banner then).
function Trials.active(): boolean
	return route ~= nil
end

-- (tools/emulate/trials.luau feeds events straight in, for previews; _step moves the guide.)
Trials._step = RouteGuide.step
Trials._event = onEvent
Trials._card = showCard
Trials._watch = watchGates

function Trials.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local r = remotes:WaitForChild("Trial", 60) :: RemoteEvent?
		if not r then
			return
		end
		remote = r
		r.OnClientEvent:Connect(function(e: any)
			safe(function()
				onEvent(e, true)
			end)
		end)
	end)
	RunService.RenderStepped:Connect(function()
		if not route then
			return
		end
		local now = workspace:GetServerTimeNow()
		RouteGuide.step()
		watchGates()
		if goAt then
			local left = math.ceil(goAt - now)
			if left ~= lastCount and left >= 1 and left <= 3 then
				lastCount = left
				bigText(tostring(left), Color3.fromHex("#ffd23f"))
				safe(function()
					Sfx.countdown(false)
				end)
			end
			if timeLabel then
				-- A race's grid waits for the others: show how long till GO.
				Ui.setText(timeLabel, if left > 3 then `GO in {left}` else "0.00")
			end
			if cpLabel and route.race then
				local laps = route.laps
				local street = TrialRoutes.get(route.id)
				say(if route.secs and left <= 3 then "Slide round the rings!" elseif left > 3 then (if route.gates then "Go through the gates!" elseif street then "Race to the FINISH arch!" elseif laps and laps > 1 then `{laps} laps! Wait for green` else "Follow the arrows!") else `{string.upper(route.name)}{if route.leg then ` {route.leg}` else ""}`)
			end
		elseif startAt and timeLabel then
			-- (A race against a set time counts down what's left of it.)
			local ms = if route.secs then math.max(route.secs - (now - startAt), 0) * 1000 else (now - startAt) * 1000
			Ui.setText(timeLabel, TrialRoutes.format(ms))
			if route.line then
				setCp()
			end
		end
	end)
end

return Trials
