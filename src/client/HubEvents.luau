--!strict
-- The hub's hourly events on the client (server/HubEvents runs them, shared/HubEvents has the
-- timetable):
--   - a pill under the HUD's top left: what's on now or next and the countdown; a tap takes you
--     there while it's on or about to start;
--   - the fight: a THROW button (and click, tap, F or R2) while you're on foot in the hub's
--     square, the balls everyone throws (drawn here from the server's throw, so they fly
--     smoothly), a splat on screen when you're hit, a toast when you hit someone;
--   - the events' announcements as toasts.
-- The race's rings, timer and result card are client/Trials'.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Ev = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HubEvents")) :: any
local HostEvents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HostEvents")) :: any
local Motion = require(script.Parent.Motion)
local Ui = require(script.Parent.Ui)
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Trials = require(script.Parent.Trials) :: any
local RacewayHud = require(script.Parent.RacewayHud) :: any
local RaceLock = require(script.Parent.RaceLock) :: any
local Exploring = require(script.Parent.Exploring)
local Notices = require(script.Parent.Notices) :: any
local Fireworks = require(script.Parent.Fireworks) :: any
local store = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("store")) :: any

local HubEvents = {}

local player = Players.LocalPlayer
local remote: RemoteEvent? = nil
local info: any = nil -- Workspace's HubEvent attribute, decoded

local pill: Frame? = nil
local title: TextLabel? = nil
local sub: TextLabel? = nil
local throwButton: Frame? = nil
local raceBanner: Frame? = nil
local raceLine: TextLabel? = nil
local raceSub: TextLabel? = nil
local lastThrow = 0
local pillUp = false -- whether the pill is up (refresh)
local pillFireworks = false -- the pill is showing a New Year's fireworks show (client/Fireworks)

local function root(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

-- New players see none of it until the tutorial's done: the GRAND PRIX: LIVE! pill and its
-- announcements landed over the building the tutorial points at (phone play-through 2026-12-25).
local function inTutorial(): boolean
	local s = store.useGame.getState()
	return s.level ~= nil and (s.tutorial or 99) < 99
end

local function safe(fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("HubEvents:", err)
	end
end

local function toast(text: string)
	local r = root()
	local list = r and r:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(4, function()
		Motion.out(t)
	end)
end

local function nameOf(id: string?): (string, string)
	local k = id and Ev.get(id)
	if not k then
		return "", ""
	end
	if k.id == "snow" and info then
		return info.fight or k.name, info.icon or k.emoji
	end
	return k.name, k.emoji
end

-- Takes the player to the Hub event on now (want: only that one, "meet", "race" or "snow"), as
-- tapping the pill does; when it isn't on, says when it next starts on their own clock. The pill
-- and the Events menu's Go use it.
function HubEvents.join(want: string?)
	if info and info.id and remote and (want == nil or info.id == want) then
		if info.id == "race" then
			-- The Grand Prix: pick a track first (client/GpPick sends "go" with it).
			local r = root()
			if r then
				require(script.Parent.GpPick).open(r)
			end
			return
		end
		remote:FireServer("go")
		local k = Ev.get(info.id)
		if k then
			toast(if k.id == "snow" then `{info.icon or k.emoji} On foot in the Hub: click, tap or press F to throw!` else `{k.emoji} {k.blurb}`)
		end
		return
	end
	local id = want or (info and info.nextId)
	if id then
		local name, emoji = nameOf(id)
		local at = if want then Ev.nextStart(id, workspace:GetServerTimeNow()) else info.nextAt
		toast(`{emoji} {name} starts at {Ev.localTime(at)}. One every hour!`)
	end
end

-- ---------- The pill ----------

-- A live event's message (client/LiveBanner), shown on the pill in turns, or nil.
HubEvents.liveLine = nil :: string?

local function buildPill()
	local r = root()
	-- Under the HUD's top-left block (Hud's Left frame, so it moves with it on phones).
	local left = r and r:FindFirstChild("Left")
	if not left or pill then
		return
	end
	local shadow, face = Ui.pill({ Name = "HubEventPill", Visible = false, ZIndex = 20, Position = UDim2.fromOffset(0, 126), Size = UDim2.fromOffset(236, 44), Parent = left }, 16)
	title = Ui.text({ Text = "", TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 3), Size = UDim2.new(1, -20, 0, 20), Shadow = 1.5, ZIndex = 21, TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })
	sub = Ui.text({ Text = "", TextSize = 12, Body = true, Weight = "heavy", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromHex("#c6d7ee"), Position = UDim2.fromOffset(12, 22), Size = UDim2.new(1, -20, 0, 16), ZIndex = 21, TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })
	local tap = Ui.new("TextButton", { Name = "Tap", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 22, Parent = face })
	tap.Activated:Connect(function()
		if pillFireworks then
			Fireworks.watch()
			return
		end
		HubEvents.join(nil)
	end)
	pill = shadow
end

-- World signs (Meet Lot, Raceway gate) showing each event's next start on this player's clock.
local CollectionService = game:GetService("CollectionService")
local function refreshSigns()
	local t = workspace:GetServerTimeNow()
	for _, label in CollectionService:GetTagged(Ev.TIME_TAG) do
		local id = label:GetAttribute("EventId")
		if label:IsA("TextLabel") and type(id) == "string" then
			local text = Ev.signText(Ev.nextStart(id, t))
			if label.Text ~= text then
				label.Text = text
			end
		end
	end
end

local function refresh()
	safe(refreshSigns)
	if not pill then
		buildPill()
	end
	if not pill or not title or not sub or not info then
		return
	end
	local t = workspace:GetServerTimeNow()
	-- New Year's Eve: a fireworks show near or on takes the pill (client/Fireworks), but not from
	-- a snowball fight that's still on.
	local fw = if info.phase == "live" and info.id == "snow" then nil else Fireworks.pill(t)
	pillFireworks = fw ~= nil
	if fw then
		Ui.setText(title, fw.title)
		Ui.setText(sub, fw.sub)
	elseif info.phase == "live" then
		local name, emoji = nameOf(info.id)
		Ui.setText(title, `{emoji} {name}: LIVE!`)
		local line = `{Ev.clock(info.to - t)} left   Tap to join`
		if info.id == "snow" and type(info.scores) == "table" and info.scores[1] then
			line = `Top: {info.scores[1].n} ({info.scores[1].s})   {Ev.clock(info.to - t)} left`
		elseif info.id == "race" then
			-- Either track's countdown first, then a race on, else pick one.
			local soonest, racing = nil, false
			for _, v in Ev.VENUES do
				local heat = Ev.heatOf(info, v.key)
				local goAt = if type(heat) == "table" then heat.goAt else nil
				if type(goAt) == "number" then
					if goAt > t then
						soonest = if soonest then math.min(soonest, goAt) else goAt
					else
						racing = true
					end
				end
			end
			if soonest then
				line = `GO in {math.ceil(soonest - t)}! Join now`
			elseif racing then
				line = "Race on! Tap to pick a track"
			else
				line = "Tap to pick a track!"
			end
		elseif info.id == "meet" and type(info.cars) == "number" then
			-- Where it is and what a tap does: "0 cars parked" told a new player neither
			-- (phone play-through 2026-12-21).
			line = `Tap to park at the Hub   {Ev.clock(info.to - t)} left`
		end
		Ui.setText(sub, line)
	elseif info.phase == "soon" then
		local name, emoji = nameOf(info.id)
		Ui.setText(title, `{emoji} {name}`)
		Ui.setText(sub, `At {Ev.localTime(info.from)}   Tap to go`)
	else
		local name, emoji = nameOf(info.nextId)
		Ui.setText(title, `{emoji} Next: {name}`)
		Ui.setText(sub, `At {Ev.localTime(info.nextAt)} (in {Ev.clock(info.nextAt - t)})`)
	end
	-- A live event from the owner's panel (client/LiveBanner) shares this one tag rather than
	-- pinning its own banner over the screen: its words take the tag in turns with the Hub's
	-- (every 4 s while one of the Hub's is on, else the whole time). So does the 2x Coins hour.
	local turns: { { string } } = {}
	if HubEvents.liveLine then
		table.insert(turns, { "📢 LIVE EVENT", HubEvents.liveLine })
	end
	local coinsTo = HostEvents.coinsUntil(t)
	if coinsTo then
		table.insert(turns, { "💰 2x COINS: LIVE!", `{Ev.clock(coinsTo - t)} left   Go earn!` })
	end
	-- Up only while something's on or about to be (Kegan's pick, 2026-12-28: "event pill only when
	-- live or soon"), and never in the tutorial. (Set only on a change: Hud hides the pill under
	-- menus and while driving, and keeps what it should be once they're gone.)
	local want = not inTutorial() and (fw ~= nil or info.phase == "live" or info.phase == "soon" or #turns > 0)
	if want ~= pillUp then
		pillUp = want
		pill.Visible = want
	end
	local hubs = if info.phase == "live" then 1 else 0
	local turn = if #turns > 0 then math.floor(os.clock() / 4) % (#turns + hubs) + 1 - hubs else 0
	local showLive = turn > 0
	if showLive then
		Ui.setText(title, turns[turn][1])
		Ui.setText(sub, turns[turn][2])
	end
	-- The face glows gold while one's on.
	local face = pill:FindFirstChild("Face") :: Frame?
	if face then
		local live = info.phase == "live" or (fw ~= nil and fw.live) or showLive
		local stroke = face:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if live then Color3.fromHex("#ffd23f") else Color3.new(0, 0, 0)
		end
	end
end

-- ---------- The Grand Prix banner ----------
-- Near the raceway grid while the Grand Prix is on (and this player isn't racing): a big banner
-- at the top saying what to do, so nobody has to guess.

local function setRaceBanner(text: string?, sub: string?)
	if not text then
		if raceBanner then
			raceBanner:Destroy()
			raceBanner, raceLine, raceSub = nil, nil, nil
		end
		return
	end
	if not raceBanner then
		local r = root()
		if not r then
			return
		end
		local shadow, face = Ui.shadowed({
			Name = "RaceHint",
			ZIndex = 38,
			AnchorPoint = Vector2.new(0.5, 0),
			-- Under the event pill (top left), so they never overlap on a phone.
			Position = UDim2.new(0.5, 0, 0, 192),
			Size = UDim2.new(0.9, 0, 0, 84),
			Parent = r,
		}, { radius = 18, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
		local cap = Instance.new("UISizeConstraint")
		cap.MaxSize = Vector2.new(680, 84)
		cap.Parent = shadow
		Ui.gradient("#ff5c76", "#c81e3c").Parent = face
		raceLine = Ui.text({ Text = "", TextSize = 24, TextScaled = true, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 34), Stroke = 2, Shadow = 2, ZIndex = 39, Parent = face })
		raceSub = Ui.text({ Text = "", TextSize = 17, TextScaled = true, Body = true, Weight = "heavy", Position = UDim2.fromOffset(14, 46), Size = UDim2.new(1, -28, 0, 26), Stroke = 1.5, ZIndex = 39, Parent = face })
		-- Scaled down to fit a phone, never past their sizes on a big screen.
		for _, pair in { { raceLine, 24 }, { raceSub, 17 } } do
			local l = pair[1] :: TextLabel
			for _, t in { l, l:FindFirstChild("Face") } do
				if t then
					Ui.new("UITextSizeConstraint", { MaxTextSize = pair[2], MinTextSize = 10, Parent = t })
				end
			end
		end
		raceBanner = shadow
		-- Below the Raceway lap card when one is up (RacewayHud.layout keeps the stack apart).
		RacewayHud.layout()
		Motion.pop(shadow)
	end
	if raceLine then
		Ui.setText(raceLine, text)
	end
	-- (Narrower beside the corner pieces, but never so narrow its line shrinks: RacewayHud fit.)
	if raceBanner then
		raceBanner:SetAttribute("FitMin", math.max(440, Ui.textWidth(text, 22) + 28))
	end
	if raceSub then
		Ui.setText(raceSub, sub or "")
	end
	-- Just the one line, as wide as its words, on every screen (Kegan, 2026-12-21: the race screen
	-- was "incredibly busy"; 2026-12-26: the Grand Prix "takes up the entire" screen). The track
	-- picker and the grid's own sign say the rest.
	local slim = true
	local h = if slim then 52 else 84
	-- (Slim, it's only as wide as its line.)
	local size = if slim then UDim2.new(0, Ui.textWidth(text, 24) + 48, 0, h) else UDim2.new(0.9, 0, 0, h)
	if raceBanner and raceSub and raceLine and raceBanner.Size ~= size then
		raceBanner.Size = size
		local cap = raceBanner:FindFirstChildOfClass("UISizeConstraint")
		if cap then
			cap.MaxSize = Vector2.new(cap.MaxSize.X, h)
		end
		raceSub.Visible = not slim
		raceLine.Position = UDim2.fromOffset(14, if slim then 8 else 10)
		RacewayHud.layout()
	end
end

local function updateRaceBanner()
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	-- (Nor while exploring underground: the Depths lie under the grid.)
	-- (And it gives way to a notice or an arrival title: one banner at a time.)
	if not hrp or Exploring.active() or Notices.taken() then
		setRaceBanner(nil)
		return
	end
	local p = hrp.Position
	setRaceBanner(Ev.raceHint(info, p.X, p.Z, player:GetAttribute("Driving") == true, Trials.active(), workspace:GetServerTimeNow()))
end

-- ---------- Throwing ----------

local function canThrow(): boolean
	if not info or info.id ~= "snow" or info.phase ~= "live" then
		return false
	end
	if player:GetAttribute("Driving") == true then
		return false
	end
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return hrp ~= nil and Ev.inArena(hrp.Position.X, hrp.Position.Z)
end

local function throw(dir: Vector3)
	if not remote or not canThrow() then
		return
	end
	local t = os.clock()
	if t - lastThrow < Ev.THROW.every then
		return
	end
	lastThrow = t
	remote:FireServer("throw", dir)
end

local function aimFromScreen(x: number, y: number): Vector3
	local cam = workspace.CurrentCamera
	return cam:ScreenPointToRay(x, y).Direction
end

local function setThrowButton(show: boolean)
	if show and not throwButton then
		local r = root()
		if not r then
			return
		end
		local icon = if info and info.icon then info.icon else "❄️"
		local shadow = Ui.button({ Name = "ThrowButton", ZIndex = 30, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, 0.58, 0), Size = UDim2.fromOffset(92, 92), Parent = r }, "garage", function()
			throw(workspace.CurrentCamera.CFrame.LookVector)
		end, { radius = 46, stroke = 3, drop = 4, dark = 0.35, text = `{icon}\nTHROW`, textSize = 18, textShadow = 1.5 })
		throwButton = shadow
	elseif not show and throwButton then
		throwButton:Destroy()
		throwButton = nil
	end
end

-- ---------- The balls ----------

type Ball = { part: BasePart, p0: { number }, v: { number }, t0: number, by: number, last: Vector3 }
local balls: { [number]: Ball } = {}
local folder: Folder? = nil

local function puff(at: Vector3, snow: boolean)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = if snow then Enum.Material.Snow else Enum.Material.Glass
	p.Color = if snow then Color3.new(1, 1, 1) else Color3.fromHex("#4fc3f7")
	p.Transparency = 0.2
	p.Size = Vector3.new(1.5, 1.5, 1.5)
	p.CFrame = CFrame.new(at)
	p.Parent = workspace
	safe(function()
		if snow then
			Sfx.event.hit(p)
		else
			Sfx.play("arcade-splash", { at = p, volume = 0.35 })
		end
	end)
	local tw = TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(6, 6, 6), Transparency = 1 })
	tw.Completed:Connect(function()
		p:Destroy()
	end)
	tw:Play()
end

local function drop(id: number, at: Vector3?)
	local b = balls[id]
	if not b then
		return
	end
	balls[id] = nil
	local snow = b.part.Material == Enum.Material.Snow
	b.part:Destroy()
	if at then
		puff(at, snow)
	end
end

local function addBall(e: any)
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "HubBalls"
		f.Parent = workspace
		folder = f
	end
	local p = Instance.new("Part")
	p.Name = "Ball"
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = Vector3.new(1.6, 1.6, 1.6)
	if e.snow then
		p.Material = Enum.Material.Snow
		p.Color = Color3.new(1, 1, 1)
	else
		p.Material = Enum.Material.SmoothPlastic
		p.Color = ({ Color3.fromHex("#ff5c8a"), Color3.fromHex("#4fc3f7"), Color3.fromHex("#ffd23f"), Color3.fromHex("#8fd14f") })[e.id % 4 + 1]
		p.Reflectance = 0.2
	end
	local at = Vector3.new(e.p[1], e.p[2], e.p[3])
	p.CFrame = CFrame.new(at)
	p.Parent = folder
	safe(function()
		Sfx.play("snow-throw", { at = p })
	end)
	balls[e.id] = { part = p, p0 = e.p, v = e.v, t0 = e.t0, by = e.by, last = at }
end

local rayParams: RaycastParams? = nil

local function stepBalls()
	local t = workspace:GetServerTimeNow()
	for id, b in balls do
		local age = t - b.t0
		if age > Ev.THROW.life then
			drop(id, nil)
			continue
		end
		local x, y, z = Ev.ballAt(b.p0, b.v, math.max(0, age))
		local pos = Vector3.new(x, y, z)
		local thrower = Players:GetPlayerByUserId(b.by)
		if not rayParams then
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rayParams = rp
		end
		local params = rayParams :: RaycastParams
		params.FilterDescendantsInstances = { folder :: any, thrower and thrower.Character :: any }
		local hit = workspace:Raycast(b.last, pos - b.last, params)
		if hit then
			-- The server says who was hit; this just stops the ball where it lands.
			drop(id, hit.Position)
			continue
		end
		b.part.CFrame = CFrame.new(pos)
		b.last = pos
	end
end

-- ---------- Splats ----------

local function splat(by: string)
	local r = root()
	if not r then
		return
	end
	local snow = not info or info.icon ~= "🎈"
	local f = Ui.new("Frame", { Name = "Splat", ZIndex = 70, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.3 + math.random() * 0.4, 0.35 + math.random() * 0.3), Size = UDim2.fromOffset(260, 220), BackgroundColor3 = if snow then Color3.new(1, 1, 1) else Color3.fromHex("#4fc3f7"), BackgroundTransparency = 0.1, Rotation = math.random(-20, 20), Parent = r }, { Ui.round() })
	for k = 1, 5 do
		local a = k / 5 * math.pi * 2
		Ui.new("Frame", { ZIndex = 70, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.cos(a) * 130, 0.5, math.sin(a) * 110), Size = UDim2.fromOffset(70, 60), BackgroundColor3 = f.BackgroundColor3, BackgroundTransparency = 0.1, Parent = f }, { Ui.round() })
	end
	local tw = TweenService:Create(f, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 })
	for _, c in f:GetChildren() do
		if c:IsA("Frame") then
			TweenService:Create(c, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
		end
	end
	tw.Completed:Connect(function()
		f:Destroy()
	end)
	tw:Play()
	Notices.toast(`💥 SPLAT! {by} got you!`, "activity", "snowsplat")
	safe(function()
		if snow then
			Sfx.event.hit()
		else
			Sfx.arcade.splash()
		end
	end)
end

-- ---------- Events ----------

local function onEvent(e: any)
	if type(e) ~= "table" then
		return
	end
	if e.op == "toast" and type(e.text) == "string" then
		-- (The Hub's news waits while exploring a secret place: client/Exploring.)
		if Exploring.active() or inTutorial() then
			return
		end
		-- "nextOf": the event that just ended; add when it's next on this player's clock.
		local text = e.text
		if type(e.nextOf) == "string" and Ev.get(e.nextOf) then
			text ..= ` Next one at {Ev.localTime(Ev.nextStart(e.nextOf, workspace:GetServerTimeNow()))}!`
		end
		-- The world's news: its turn in the main screen's one spot (client/Notices), after the
		-- player's own, not during a race; a newer word on the Hub's events replaces one still
		-- waiting.
		Notices.toast(text, "news", "hub")
		safe(function()
			Sfx.notify()
		end)
	elseif e.op == "ball" and type(e.p) == "table" and type(e.v) == "table" then
		addBall(e)
	elseif e.op == "pop" and type(e.id) == "number" then
		local at = if type(e.at) == "table" then Vector3.new(e.at[1], e.at[2], e.at[3]) else nil
		drop(e.id, at)
	elseif e.op == "splat" then
		splat(tostring(e.by or "Someone"))
	elseif e.op == "hit" then
		Notices.toast(`🎯 Hit {e.name}! That's {e.score}.`, "activity", "snowhit")
		safe(function()
			Sfx.coin()
		end)
	end
end
-- (tools/emulate feeds events straight in, for previews.)
HubEvents._event = onEvent

local function readInfo()
	local raw = workspace:GetAttribute("HubEvent")
	if type(raw) ~= "string" then
		return
	end
	local ok, v = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if ok and type(v) == "table" then
		-- The event bell when one starts (not on joining part way through one).
		if info and v.phase == "live" and (info.phase ~= "live" or info.id ~= v.id) then
			safe(Sfx.event.bell)
		end
		info = v
	end
end

-- (tools/emulate/hubevents.luau: reads the attribute and draws the pill, and the THROW button.)
function HubEvents._preview(button: boolean)
	readInfo()
	refresh()
	if button then
		setThrowButton(true)
	end
end

-- (tools/emulate/hubevents.luau: the Grand Prix banner for a player at (x, z).)
function HubEvents._previewBanner(x: number, z: number, driving: boolean)
	readInfo()
	-- (Not in a lap race on the same track: it asked a racer to stop on the grid, Studio check 2026-12-28.)
	local lapping = RaceLock.any(function(key: string)
		return key == "lap"
	end)
	setRaceBanner(Ev.raceHint(info, x, z, driving, lapping or Trials.active(), workspace:GetServerTimeNow()))
end

function HubEvents.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local r = remotes:WaitForChild("HubEvent", 60) :: RemoteEvent?
		if not r then
			return
		end
		remote = r
		r.OnClientEvent:Connect(function(e: any)
			safe(function()
				onEvent(e)
			end)
		end)
	end)
	readInfo()
	workspace:GetAttributeChangedSignal("HubEvent"):Connect(readInfo)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonR2 then
			throw(workspace.CurrentCamera.CFrame.LookVector)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and canThrow() then
			throw(aimFromScreen(input.Position.X, input.Position.Y))
		end
	end)
	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		if next(balls) ~= nil then
			safe(stepBalls)
		end
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		safe(function()
			refresh()
			setThrowButton(canThrow())
			updateRaceBanner()
		end)
	end)
end

return HubEvents
