--!strict
-- Daily Rewards: the 7-day login streak (gifts and rules in shared/LoginRewards, the streak kept
-- by server/LoginRewards). Over them the streak: 🔥 days in a row, the week's Streak Shield and a
-- bar to the streak prizes at Day 7, 14 and 30. Seven big tiles in a row: days already taken are
-- green with a tick, today's is gold and wiggles, Day 7 is the purple prize. One big CLAIM!
-- button; once claimed, tomorrow's card turns gold with its countdown, and the TODAY row
-- (Daily Spin, goals, Daily Run, event, each with GO) takes the button's place. The 📅 button in the HUD's top-right row opens it, with a badge while today's
-- reward waits; client/Popups/LoginRewards opens it by itself on the first login of the day.
-- Kegan's rules: big bold words, big icons, few words.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local Motion = require(script.Parent.Parent.Motion)
local UIMotion = require(script.Parent.Parent.UIMotion) :: any
local Juice = require(script.Parent.Parent.Juice) :: any
local Icons = require(script.Parent.Parent.Icons) :: any
local RewardPic = require(script.Parent.Parent.RewardPic)
local TapCue = require(script.Parent.Parent.TapCue) :: any
local Shared = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LoginRewards")) :: any
local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local daily = require(Game.daily) :: any

local Login = {}
Login.id = "login"
Login.hudOrder = 1

local me = Players.LocalPlayer
local level = 1

local WHY = {
	["slow down"] = "One moment…",
	busy = "Couldn't claim right now. Try again.",
	claimed = "Already claimed today!",
	["town not loaded"] = "Your town is still loading",
}

Ui.COLORS.loginDone = Ui.COLORS.loginDone or { "#8ef05c", "#2fae35" }
Ui.COLORS.loginToday = Ui.COLORS.loginToday or { "#ffe066", "#ffb300" }
Ui.COLORS.loginLater = Ui.COLORS.loginLater or { "#ffffff", "#dfe7f3" }
Ui.COLORS.loginBig = Ui.COLORS.loginBig or { "#c08bff", "#6a2cff" }
Ui.COLORS.loginTomorrow = Ui.COLORS.loginTomorrow or { "#ffec8a", "#ffd45a" }
Ui.COLORS.loginTodayDone = Ui.COLORS.loginTodayDone or { "#effbea", "#cdeec4" }

-- The server's clock (the preview harness can pin it).
Login.now = function(): number
	return workspace:GetServerTimeNow()
end

-- The player's streak (nil until the server has loaded it).
function Login.record(): any
	return Shared.decode(me:GetAttribute("Login"))
end

-- Today's reward still to claim (false while not loaded).
function Login.due(): boolean
	local rec = Login.record()
	return rec ~= nil and Shared.nextOf(rec, Shared.dayOf(Login.now())) ~= nil
end

local function hms(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d:%02d", s // 3600, (s // 60) % 60, s % 60)
end

local INK = Color3.fromHex("#14213d")

-- A part's picture (client/RewardPic): the exact prize, as the Advent Calendar's gift card shows it.
local picture = RewardPic.draw

-- What's left to do today, for the TODAY row under the cards once today's gift is claimed (Kegan
-- picked "Build all as shown", 2026-12-22): the Daily Spin, the 3 daily goals (done once their
-- chest is open), the Daily Run, and the week's event. s: the town's state.
function Login.todayList(s: any): { { id: string, label: string, done: boolean } }
	local spun = s.lastDaily == store.today()
	local n = data.TASKS_PER_PERIOD
	local done = if s.quests then #store.periodDone(s.quests, "daily") else 0
	local chest = s.quests ~= nil and store.chestOpened(s.quests, "daily")
	local ok, run = pcall(daily.dailyRun)
	local ran = ok and type(s.daily) == "table" and s.daily.day == run.day and s.daily.best ~= nil
	return {
		{ id = "spin", label = "SPIN", done = spun },
		{ id = "goals", label = `GOALS {math.min(done, n)}/{n}`, done = chest == true },
		{ id = "run", label = "DAILY RUN", done = ran == true },
		{ id = "event", label = "EVENT", done = false },
	}
end

-- Each TODAY tile's picture block colours and where its GO goes.
local TODAY_LOOK = {
	spin = { "#ffc46b", "#f57c00" },
	goals = { "#6ab8ff", "#1e63d6" },
	run = { "#7be37b", "#2e9e3a" },
	event = { "#c49bff", "#6a3cd6" },
}
local function goToday(ctx: any, id: string)
	if id == "spin" then
		ctx.open("daily")
	elseif id == "goals" then
		ctx.open("goals", "daily")
	elseif id == "run" then
		ctx.open("race", "daily")
	else
		ctx.open("events")
	end
end

function Login.open(ctx: any, arg: any?): Instance
	local overlay, sheet, panelBody, extras = Ui.panel(ctx.gui, "Daily Rewards", { width = 800, height = 590, onClose = ctx.close })
	-- Everything sits in one frame laid out for a body DESIGN_H tall, shrunk evenly when the sheet
	-- is shorter: on a phone under Roblox's top bar the TODAY row ran over the cards' hanging ticks
	-- and countdown (Studio check 2026-12-25). (Measured with a 100-unit probe, not by adding up
	-- UIScales, which goes wrong live.)
	local DESIGN_H = 466
	local body = Ui.new("Frame", { Name = "Fit", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = panelBody })
	body:SetAttribute("Flat", true)
	local fitScale = Ui.new("UIScale", { Parent = body })
	local probe = Ui.new("Frame", { Name = "Probe", BackgroundTransparency = 1, Size = UDim2.fromOffset(100, 100), Parent = panelBody })
	local function refit()
		local unit = probe.AbsoluteSize.Y / 100
		local abs = panelBody.AbsoluteSize
		if unit <= 0 or abs.Y <= 0 then
			return
		end
		local w, h = abs.X / unit, abs.Y / unit
		local k = math.min(1, h / DESIGN_H)
		fitScale.Scale = k
		body.Size = if k < 1 then UDim2.fromOffset(w / k, h / k) else UDim2.fromScale(1, 1)
	end
	panelBody:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	probe:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	task.defer(refit)
	local _ = sheet
	-- The Daily Treasure Hunt's map (client/Panels/Hunt; Kegan, 2026-12-23: opened from a menu
	-- already there, no new HUD key), shining while today's chest is still in the ground.
	do
		local _, huntFace = Ui.button({ Name = "Hunt", LayoutOrder = 1, Size = UDim2.fromOffset(196, 40), Parent = extras }, "gold", function()
			ctx.open("hunt")
		end, { radius = 12, text = "🗺️ TREASURE HUNT", textSize = 17, textColor = INK })
		local ok, TreasureHunt = pcall(require, script.Parent.Parent.TreasureHunt)
		if ok and not (TreasureHunt :: any).state().dug then
			Ui.shine(huntFace)
		end
	end

	-- 🔥 N DAYS IN A ROW, the week's Streak Shield, and the streak bar to Day 30's prize.
	local top = Ui.new("Frame", { Name = "Streak", Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 0, 76), BackgroundTransparency = 1, Parent = body })
	top:SetAttribute("Flat", true)
	local shield = Ui.new("TextButton", { Name = "Shield", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0, 28), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = Ui.WHITE, Parent = top }, {
		Ui.round(),
		Ui.stroke(3, INK),
	})
	local shieldFill = Ui.gradient("#ffe97a", "#ffc23a")
	shieldFill.Parent = shield
	local shieldIcon = Ui.text({ Name = "Icon", Text = "🛡️", TextSize = 26, Size = UDim2.fromScale(1, 1), Parent = shield })
	-- Luckiest Guy stands its capitals ~15% of the line above the middle (shared/SignText), so the
	-- line drops 4px to sit level with the shield's middle and the streak bar.
	local streak = Ui.text({ Name = "Text", Text = "", TextSize = 28, TextColor3 = Color3.fromHex("#ff7a00"), Stroke = 2.5, StrokeColor = INK, Shadow = 2, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 54, 0, 32), Size = UDim2.fromOffset(300, 38), Parent = top })
	local track = Ui.new("Frame", { Name = "Track", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 372, 0, 28), Size = UDim2.new(1, -372 - 34, 0, 14), BackgroundColor3 = Color3.fromHex("#d3dcec"), Parent = top }, {
		Ui.round(),
	})
	local fill = Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Ui.WHITE, Parent = track }, {
		Ui.round(),
		Ui.gradient("#ffc23a", "#ff5a1a"),
	}), 14)
	;(fill:FindFirstChildOfClass("UIGradient") :: UIGradient).Rotation = 0
	local marks = Ui.new("Frame", { Name = "Marks", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = track })
	marks:SetAttribute("Flat", true)

	-- The seven days.
	local row = Ui.new("Frame", { Name = "Days", Position = UDim2.fromOffset(10, 80), Size = UDim2.new(1, -20, 0, 266), BackgroundTransparency = 1, Parent = body }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }),
	})
	row:SetAttribute("Flat", true)

	-- The CLAIM! button, then the TODAY row in its place.
	local bottom = Ui.new("Frame", { Name = "Bottom", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.new(1, -20, 0, 78), BackgroundTransparency = 1, Parent = body })
	bottom:SetAttribute("Flat", true)
	local busy = false
	local tiles: { [number]: GuiObject } = {}
	local redraw: (first: boolean?) -> ()
	local claimedNow = false
	local bounce = TapCue.bouncer()
	local nextTile: GuiObject? = nil
	Motion.loop(bottom, function()
		bounce(nextTile, os.clock())
	end)

	-- Width units: days 1-6 take 1, Day 7 takes 1.5.
	local UNITS = 6 + 1.5
	local claim: () -> ()
	local function drawTile(step: number, state: string, first: boolean)
		local big = Shared.GIFTS[step].big == true
		local colors = if state == "done" then "loginDone" elseif state == "today" then "loginToday" elseif state == "tomorrow" then "loginTomorrow" elseif big then "loginBig" else "loginLater"
		local w = if big then 1.5 else 1
		-- (The six 10px gaps come off the seven cards, 6 x 8 + 12, so the row ends level with the one below.)
		-- Every card the same height; today's stands out by colour, its glow and its bobbing prize.
		local holder = Ui.new("Frame", { Name = `Day{step}`, LayoutOrder = step, Size = UDim2.new(w / UNITS, if big then -12 else -8, 1, -30), BackgroundTransparency = 1, Parent = row })
		holder:SetAttribute("Flat", true)
		local today = state == "today"
		if today then
			local glow = Ui.new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.49), Size = UDim2.new(1, 14, 1, 12), BackgroundColor3 = Color3.fromHex("#ffd23f"), BackgroundTransparency = 0.45, ZIndex = 0, Parent = holder }, { Ui.corner(24) })
			Motion.loop(glow, function(t: number)
				glow.BackgroundTransparency = 0.4 + 0.25 * math.sin(t * 3)
			end)
		end
		-- Today's card is a button too (tap it to claim), pressing down like the CLAIM! key.
		local _, face = Ui.shadowed({ Name = "Tile", Size = UDim2.new(1, 0, 1, 0), Parent = holder }, { radius = 18, stroke = 3.5, drop = 6, colors = colors, class = if today then "TextButton" else "Frame" })
		face:SetAttribute("State", state)
		if today then
			(face :: any).Text = "";
			(face :: any).AutoButtonColor = false;
			(face :: any).Activated:Connect(function()
				claim()
			end)
		end
		local light = (state == "later" and not big) or state == "tomorrow"
		local ink = if light then INK else Ui.WHITE
		-- Tomorrow's card: its gold colour, an orange day name and the countdown hanging under it say
		-- "next" (the word TOMORROW doesn't fit a card on a phone at a readable size).
		Ui.text({ Name = "Day", Text = `DAY {step}`, TextSize = 24, TextColor3 = if state == "tomorrow" then Ui.WHITE else ink, Stroke = if light and state ~= "tomorrow" then nil else 2, StrokeColor = if state == "tomorrow" then Color3.fromHex("#b84300") else INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.new(1, -16, 0, 28), ZIndex = 3, Parent = face })
		local chips = Shared.chips(step, level)
		local main = chips[1]
		-- The main prize: a big picture with its amount right under it.
		local picSize = if big then 76 else 64
		local pic = picture(main.kind, main.icon, face, picSize, UDim2.new(0.5, 0, 0, 42 + picSize / 2), 3)
		Ui.text({ Name = "Amount", Text = main.text, TextSize = 26, TextColor3 = ink, Stroke = if light then nil else 2, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 44 + picSize), Size = UDim2.new(1, -6, 0, 28), ZIndex = 4, Parent = face })
		-- The rest: small picture + amount, one per line along the bottom.
		local rest = {}
		for i = 2, #chips do
			table.insert(rest, chips[i])
		end
		for i, c in rest do
			local line = Ui.new("Frame", { Name = `Line{i}`, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10 - 28 * (#rest - i)), Size = UDim2.new(1, -6, 0, 26), BackgroundTransparency = 1, ZIndex = 3, Parent = face })
			-- Picture, gap and words centred as one group, however long the amount.
			local tw = math.ceil(Ui.textWidth(c.text, 22)) + 2
			local left = -(24 + 5 + tw) / 2
			picture(c.kind, c.icon, line, 24, UDim2.new(0.5, left + 12, 0.5, 0), 4)
			Ui.text({ Text = c.text, TextSize = 22, TextColor3 = ink, Stroke = if light then nil else 2, StrokeColor = INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0.5, left + 29, 0, 0), Size = UDim2.new(0, tw, 1, 0), ZIndex = 4, Parent = line })
		end
		if state == "done" then
			for _, d in pic:GetDescendants() do
				if d:IsA("GuiObject") then
					d.BackgroundTransparency = math.max(d.BackgroundTransparency, 0.55)
					if d:IsA("TextLabel") then
						d.TextTransparency = 0.55
					elseif d:IsA("ImageLabel") then
						d.ImageTransparency = 0.55
					end
				end
			end
			-- The tick hangs below the card (Kegan: over the prize it looked odd), leaving the prize clear.
			local tick = Ui.new("Frame", { Name = "Tick", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, 10), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Ui.WHITE, ZIndex = 8, Parent = face }, {
				Ui.round(),
				Ui.stroke(3, INK),
			})
			local mark = Icons.picture("check", tick, 36)
			mark.AnchorPoint = Vector2.new(0.5, 0.5)
			mark.Position = UDim2.fromScale(0.5, 0.5)
			mark.ZIndex = 9
		elseif state == "tomorrow" then
			-- The countdown to it, hanging under the card where a claimed day's tick hangs.
			local pill = Ui.new("Frame", { Name = "Clock", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, 12), Size = UDim2.new(1, 8, 0, 32), BackgroundColor3 = Ui.WHITE, ZIndex = 8, Parent = face }, {
				Ui.corner(16),
				Ui.stroke(3, INK),
				Ui.gradient("#ff9a3a", "#f05a0a"),
			})
			local clock = Ui.text({ Name = "Time", Text = "", TextSize = 18, Stroke = 2, StrokeColor = INK, Size = UDim2.fromScale(1, 1), ZIndex = 9, Parent = pill })
			Motion.loop(clock, function()
				Ui.setText(clock, hms(Shared.untilNext(Login.now())))
			end)
		elseif today then
			-- The prize bobs and tilts; the card itself stays put (no fighting the press).
			local home = pic.Position
			Motion.loop(pic, function(t: number)
				-- (By scale: offsets are rounded to whole pixels, and it hopped a pixel at a time.)
				local tall = math.max(1, face.AbsoluteSize.Y / Ui.scaleOf(face))
				pic.Position = home + UDim2.fromScale(0, -4 / tall * math.abs(math.sin(t * 2.6)))
				pic.Rotation = 6 * math.sin(t * 2.6)
			end)
		end
		if big and state ~= "done" then
			Ui.text({ Name = "Star", Text = "⭐", TextSize = 26, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(30, 30), ZIndex = 9, Parent = face })
		end
		tiles[step] = face
		if first and Motion.live() then
			local s = Motion.scaleOf(holder)
			s.Scale = 0.2
			task.delay(0.06 + 0.05 * step, function()
				if holder.Parent then
					Motion.tween(s, 0.32, { Scale = 1 }, "Back")
				end
			end)
		end
	end

	-- The streak bar: filled to the days in a row (to 30), a round prize at Day 7, 14 and 30 (the
	-- exact item, ticked once won), each with its day under it.
	local function drawBar(rec: any, run: number)
		for _, c in marks:GetChildren() do
			c:Destroy()
		end
		local last = Shared.MILESTONES[#Shared.MILESTONES].at
		fill.Size = UDim2.fromScale(math.clamp(run / last, if run > 0 then 0.04 else 0, 1), 1)
		for i, m in Shared.MILESTONES do
			local won = Shared.won(rec, i)
			local x = m.at / last
			local holder = Ui.new("Frame", { Name = `Mark{m.at}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.5), Size = UDim2.fromOffset(52, 52), BackgroundColor3 = Ui.WHITE, ZIndex = 3, Parent = marks }, {
				Ui.round(),
				Ui.stroke(3.5, if won then Color3.fromHex("#2fae35") elseif run >= m.at - 3 then Color3.fromHex("#ff8a1a") else Color3.fromHex("#b9c5da")),
			})
			local item = Shared.milestoneItems(i)[1]
			picture(item.kind or "", item.icon, holder, 40, UDim2.fromScale(0.5, 0.5), 4)
			local chip = Ui.new("Frame", { Name = "Day", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(70, 22), BackgroundColor3 = if won then Color3.fromHex("#2fae35") else INK, ZIndex = 5, Parent = holder }, {
				Ui.corner(11),
			})
			Ui.text({ Text = if won then "✔" else `DAY {m.at}`, TextSize = 14, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = chip })
			local btn = Ui.new("TextButton", { Name = "Tap", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = holder })
			btn.Activated:Connect(function()
				local words = {}
				for _, it in Shared.milestoneItems(i) do
					table.insert(words, it.text)
				end
				ctx.toast(if won then `🔥 Won: {table.concat(words, " + ")}` else `🔥 {m.at} days in a row: {table.concat(words, " + ")}`)
			end)
		end
	end

	-- A card over the cards: the week's Streak Shield saved a missed day (before claiming), or the
	-- streak prizes just won (after). Its button runs `go` and the card goes.
	local function cardOver(name: string, build: (card: Frame) -> (), button: string, go: () -> ())
		local cover = Ui.new("TextButton", { Name = name, Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#eef3fa"), BackgroundTransparency = 0.04, ZIndex = 30, Parent = body }, {
			Ui.corner(18),
		})
		cover:SetAttribute("NoMotion", true)
		local card = Ui.new("Frame", { Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromOffset(520, 360), BackgroundTransparency = 1, ZIndex = 31, Parent = cover })
		card:SetAttribute("Flat", true)
		build(card)
		local holder = Ui.new("Frame", { Name = "Go", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(320, 66), BackgroundTransparency = 1, ZIndex = 31, Parent = card })
		local _, face = Ui.buy({ Name = "Button", Size = UDim2.fromScale(1, 1), Parent = holder }, button, "green", function()
			cover:Destroy()
			go()
		end, 32)
		Ui.shine(face)
		if Motion.live() then
			local s = Motion.scaleOf(card)
			s.Scale = 0.6
			Motion.tween(s, 0.3, { Scale = 1 }, "Back")
		end
		return cover
	end

	local function savedCard(v: any, rec: any)
		cardOver("Saved", function(card: Frame)
			local badge = Ui.new("Frame", { Name = "Badge", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(104, 104), BackgroundColor3 = Ui.WHITE, ZIndex = 32, Parent = card }, {
				Ui.round(),
				Ui.stroke(4, INK),
				Ui.gradient("#ffe97a", "#ff9a1a"),
			})
			Ui.text({ Text = "🛡️", TextSize = 60, Size = UDim2.fromScale(1, 1), ZIndex = 33, Parent = badge })
			if Motion.live() then
				Motion.loop(badge, function(t: number)
					badge.Rotation = 4 * math.sin(t * 2.2)
				end)
			end
			Ui.text({ Text = "STREAK SAVED!", TextSize = 40, TextColor3 = Color3.fromHex("#ff7a00"), Stroke = 3, StrokeColor = INK, Shadow = 2, Position = UDim2.fromOffset(0, 112), Size = UDim2.new(1, 0, 0, 46), ZIndex = 32, Parent = card })
			Ui.text({ Body = true, Weight = "heavy", Text = `You missed a day, but your free shield kept your {rec.run} day streak alive!`, TextSize = 22, TextColor3 = INK, TextWrapped = true, Position = UDim2.fromOffset(10, 160), Size = UDim2.new(1, -20, 0, 56), ZIndex = 32, Parent = card })
			Ui.text({ Body = true, Weight = "heavy", Text = "🛡️ Next free shield: Monday", TextSize = 20, TextColor3 = INK, Position = UDim2.fromOffset(0, 220), Size = UDim2.new(1, 0, 0, 28), ZIndex = 32, Parent = card })
		end, `CLAIM DAY {v.step}`, function()
			claim()
		end)
	end

	local function prizeCard(got: any)
		local rows = {}
		for _, i in got.milestones do
			for _, it in Shared.milestoneItems(i) do
				table.insert(rows, it)
			end
		end
		local runText = `{tonumber(got.run) or 0} DAYS IN A ROW!`
		cardOver("Prize", function(card: Frame)
			Ui.text({ Text = `🔥 {runText}`, TextSize = 38, TextColor3 = Color3.fromHex("#ff7a00"), Stroke = 3, StrokeColor = INK, Shadow = 2, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 46), ZIndex = 32, Parent = card })
			local list = Ui.new("Frame", { Name = "Rows", Position = UDim2.fromOffset(40, 60), Size = UDim2.new(1, -80, 0, 200), BackgroundTransparency = 1, ZIndex = 32, Parent = card }, {
				Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center }),
			})
			list:SetAttribute("Flat", true)
			for k, it in rows do
				local line = Ui.new("Frame", { Name = `Row{k}`, LayoutOrder = k, Size = UDim2.new(1, 0, 0, 84), BackgroundColor3 = Ui.WHITE, ZIndex = 32, Parent = list }, {
					Ui.corner(18),
					Ui.stroke(3, Color3.fromHex("#ffc94a")),
				})
				picture(it.kind or "", it.icon, line, 64, UDim2.new(0, 50, 0.5, 0), 33)
				Ui.text({ Text = it.text, TextSize = 26, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(96, 0), Size = UDim2.new(1, -104, 1, 0), TextWrapped = true, ZIndex = 33, Parent = line })
			end
		end, "COLLECT!", function() end)
		Juice.celebrate(3)
	end

	claim = function()
		if busy then
			return
		end
		busy = true
		local ok, got = Remote.social("login", nil, true)
		busy = false
		if not overlay.Parent then
			return
		end
		if not ok or type(got) ~= "table" then
			UIMotion.shake(bottom)
			ctx.toast(WHY[got] or "That didn't work. Try again.")
			redraw() -- brings the CLAIM button back if the Streak Saved card hid it
			return
		end
		claimedNow = true
		local step = tonumber(got.step) or 1
		local from = tiles[step]
		local at = if from then Juice.centerOf(from) else nil
		UIMotion.playSfx("reward")
		Juice.confetti(at, { count = if step == Shared.DAYS then 70 else 40, power = 0.8 })
		if step == Shared.DAYS then
			Juice.celebrate(3)
		end
		redraw()
		-- The claimed card: the whole card (shadow and all) bounces, and the tick stamps down.
		local tile = tiles[step]
		local card = tile and tile.Parent and tile.Parent.Parent
		if card and card:IsA("GuiObject") then
			Motion.pop(card, 0.35, 0.85)
			Juice.sparkles(card)
			local tick = tile:FindFirstChild("Tick")
			if tick and tick:IsA("GuiObject") then
				Motion.pop(tick, 0.4, 2.2)
			end
		end
		-- Streak prizes won by this claim: their card, with the exact items.
		if type(got.milestones) == "table" and #got.milestones > 0 then
			task.delay(0.7, function()
				if overlay.Parent then
					prizeCard(got)
				end
			end)
		end
		-- The menu stays open on the TODAY row (Kegan's pick, 2026-12-22), the Daily Spin's tile
		-- breathing as the next thing to press. Opened by itself, closing it still brings the
		-- Daily Spin next (Login.after).
		local _ = arg
	end

	local function drawToday()
		local s = store.useGame.getState()
		local list = Login.todayList(s)
		local holder = Ui.new("Frame", { Name = "Today", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = bottom })
		holder:SetAttribute("Flat", true)
		Ui.text({ Name = "Label", Text = "TODAY", TextSize = 28, TextColor3 = Color3.fromHex("#1e63d6"), Stroke = 2, StrokeColor = Ui.WHITE, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, -3), Size = UDim2.fromOffset(110, 40), Parent = holder })
		local LEFT, GAP = 112, 10
		local n = #list
		nextTile = nil
		for i, item in list do
			-- Tile i's middle: LEFT in, then n equal cells across the rest (GAP between them, the last ending with the row).
			local slot = Ui.new("Frame", { Name = `Tile_{item.id}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new((i - 0.5) / n, LEFT - GAP / 2 - (LEFT - GAP) * (i - 0.5) / n, 0.5, -3), Size = UDim2.new(1 / n, -(LEFT - GAP) / n - GAP, 1, -8), BackgroundTransparency = 1, Parent = holder })
			slot:SetAttribute("Flat", true)
			local _, face = Ui.shadowed({ Name = "Face", Size = UDim2.fromScale(1, 1), Parent = slot }, { radius = 16, stroke = 3, drop = 5, colors = if item.done then "loginTodayDone" else "loginLater", class = "TextButton" })
			local look = TODAY_LOOK[item.id]
			local block = Ui.new("Frame", { Name = "Pic", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Ui.WHITE, ZIndex = 3, Parent = face }, {
				Ui.corner(11),
				Ui.stroke(2.5, INK),
				Ui.gradient(look[1], look[2]),
			})
			if item.id == "spin" then
				Ui.text({ Text = "🎡", TextSize = 26, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = block })
			else
				local icon = Icons.draw(if item.id == "goals" then "goals" elseif item.id == "run" then "flag" else "trophy", block, 26, Ui.WHITE, Color3.fromHex(look[2]), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
				for _, d in icon:GetDescendants() do
					if d:IsA("GuiObject") then
						d.ZIndex = 4
					end
				end
			end
			-- One fixed size that fits the longest label (GOALS 0/3) 10px inside the tile.
			-- (It and the GO button under it sit centred as a pair, level with the picture.)
			Ui.text({ Name = "Label", Text = item.label, TextSize = 16, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 56, 0, 6), Size = UDim2.new(1, -66, 0, 20), ZIndex = 4, Parent = face })
			if item.done then
				local tick = Ui.new("Frame", { Name = "Tick", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 56, 1, -8), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Color3.fromHex("#2fae35"), ZIndex = 4, Parent = face }, {
					Ui.round(),
				})
				Ui.text({ Text = "✔", TextSize = 18, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = tick })
			else
				local go = Ui.new("Frame", { Name = "Go", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 56, 1, -8), Size = UDim2.fromOffset(62, 28), BackgroundColor3 = Ui.WHITE, ZIndex = 4, Parent = face }, {
					Ui.corner(10),
					Ui.stroke(2, Color3.fromHex("#1f7a2a")),
					Ui.gradient("#7be37b", "#2fae35"),
				})
				-- Luckiest Guy sits its capitals high in the line, so the word drops 1px to sit centred.
				Ui.text({ Text = "GO", TextSize = 16, Stroke = 1.5, StrokeColor = Color3.fromHex("#1f5a22"), Position = UDim2.fromOffset(0, 1), Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = go })
				if not nextTile then
					nextTile = slot
				end
			end
			(face :: any).Activated:Connect(function()
				goToday(ctx, item.id)
			end)
		end
	end

	local lastDay = Shared.dayOf(Login.now())
	local lastToday = ""
	local savedShown = false
	redraw = function(first: boolean?)
		for _, c in row:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		for _, c in bottom:GetChildren() do
			c:Destroy()
		end
		table.clear(tiles)
		nextTile = nil
		local rec = Login.record() or Shared.clean(nil)
		local today = Shared.dayOf(Login.now())
		local v = Shared.view(rec, today)
		Ui.setText(streak, if v.run >= 2 then `🔥 {v.run} DAYS IN A ROW` elseif v.run == 1 then "🔥 1 DAY" else "🔥 START YOUR STREAK!")
		-- The shield: gold while this week's is free, grey once spent.
		local free = Shared.shieldFree(rec, today) or v.saved
		shieldFill.Color = if free then Ui.seq("#ffe97a", "#ffc23a") else Ui.seq("#dfe7f2", "#c3d0e1")
		shieldIcon.TextTransparency = if free then 0 else 0.6
		drawBar(rec, if v.claimed then rec.run else v.run)
		-- Tomorrow's card once today's is claimed (not after Day 7: tomorrow starts the week again).
		local tomorrow = if v.claimed and v.step < Shared.DAYS then v.step + 1 else nil
		for step = 1, Shared.DAYS do
			local state = if step <= v.done then "done" elseif step == v.step and not v.claimed then "today" elseif step == tomorrow then "tomorrow" else "later"
			drawTile(step, state, first == true)
		end
		if v.claimed then
			drawToday()
			lastToday = table.concat((function()
				local out = {}
				for _, it in Login.todayList(store.useGame.getState()) do
					table.insert(out, it.label .. tostring(it.done))
				end
				return out
			end)(), "|")
		else
			local holder = Ui.new("Frame", { Name = "ClaimHolder", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(340, 70), BackgroundTransparency = 1, Parent = bottom })
			local _, claimFace = Ui.buy({ Name = "Claim", Size = UDim2.fromScale(1, 1), Parent = holder }, "CLAIM!", "green", claim, 38)
			Ui.shine(claimFace)
			-- A missed day the shield covers: say so before they claim.
			if v.saved and not savedShown then
				savedShown = true
				-- One green button on screen at a time: the card's own CLAIM button stands in.
				holder.Visible = false
				savedCard(v, rec)
			end
		end
	end

	redraw(true)
	-- The day turning over, and the TODAY row keeping up with the spin, goals and runs done.
	Motion.loop(top, function()
		local d = Shared.dayOf(Login.now())
		if d ~= lastDay then
			lastDay = d
			task.defer(redraw)
		end
	end)
	local todayConn = Remote.changed:Connect(function()
		if busy or lastToday == "" then
			return
		end
		local out = {}
		for _, it in Login.todayList(store.useGame.getState()) do
			table.insert(out, it.label .. tostring(it.done))
		end
		if table.concat(out, "|") ~= lastToday then
			redraw()
		end
	end)
	-- (For the preview harness, whose attribute signals never fire.)
	Login.redrawOpen = function()
		savedShown = false
		for _, c in body:GetChildren() do
			if c.Name == "Saved" or c.Name == "Prize" then
				c:Destroy()
			end
		end
		redraw()
	end
	Login.previewPrize = function(milestones: { number }, run: number)
		prizeCard({ milestones = milestones, run = run })
	end
	local conn = me:GetAttributeChangedSignal("Login"):Connect(function()
		if not busy then
			redraw()
		end
	end)
	overlay.Destroying:Connect(function()
		conn:Disconnect()
		todayConn:Disconnect()
		if claimedNow then
			task.spawn(Login.askReminders)
		end
		if Login.after then
			Login.after()
		end
	end)
	return overlay
end

-- After a claim, as the menu closes: Roblox's own "turn on notifications" prompt, so the daily
-- reminder (server/Reminders) can reach them. Roblox shows it at most once a month, never under 13
-- or to someone already opted in; we ask once a session.
local asked = false
function Login.askReminders()
	if asked or workspace:GetAttribute("RemindersOn") ~= true then
		return
	end
	asked = true
	local ok, service = pcall(function()
		return game:GetService("ExperienceNotificationService")
	end)
	if not ok or not service then
		return
	end
	local okCan, can = pcall(function()
		return service:CanPromptOptInAsync()
	end)
	if okCan and can then
		pcall(function()
			service:PromptOptIn()
		end)
	end
end

-- Run when the auto-opened menu closes (Popups/LoginRewards: the Daily Spin is next).
Login.after = nil :: (() -> ())?

-- The 📅 button in the top-right row, with a badge and a wiggle while today's reward waits.
function Login.hudButton(row: Instance, ctx: any): (any) -> ()
	-- 🎁, not 📅: Roblox draws the calendar emoji with a made-up date on it.
	local slot, face, gift = Ui.hudTile(row, "Login", Login.hudOrder, "🎁", function()
		ctx.open("login")
	end)
	slot.Visible = false
	face:SetAttribute("Tip", "Daily Rewards")
	local icon = gift :: TextLabel
	local badge, badgeText = Ui.badge(face)
	local waiting = false
	local lastState: any = nil
	local refresh: (any) -> ()
	-- The streak arriving (or changing) redraws the button without waiting for the town's refresh.
	me:GetAttributeChangedSignal("Login"):Connect(function()
		if lastState then
			refresh(lastState)
		end
	end)
	Motion.loop(face, function(t: number)
		local k = t % 3
		icon.Rotation = if waiting and k < 0.6 then 14 * math.sin(k * 22) * (1 - k / 0.6) else 0
	end)
	refresh = function(s: any)
		lastState = s
		if type(s.level) == "number" then
			level = s.level
		end
		slot.Visible = Login.record() ~= nil and (s.tutorial or 99) >= require(ReplicatedStorage.Shared.Tutorial).DONE
		waiting = slot.Visible and Login.due()
		badge.Visible = waiting
		Ui.setText(badgeText, "1")
	end
	return refresh
end

return Login
