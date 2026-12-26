--!strict
-- The Events menu: this week's event (one of four themes, Monday to Monday), this month's Void
-- Crown Championship, and the trophies you've won (shared/EventDefs, server/Events). Each event
-- shows its trophy, your points and rank, the reward track with the exact prize at each stop,
-- the top-100 trophy prizes, and every objective with its steps. The 🏆 key in the HUD's
-- top-right row opens it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local Motion = require(script.Parent.Parent.Motion)
local UIMotion = require(script.Parent.Parent.UIMotion) :: any
local RewardPic = require(script.Parent.Parent.RewardPic)
local TrophyPic = require(script.Parent.Parent.TrophyPic)
local Defs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EventDefs")) :: any

local Events = {}
Events.id = "events"
Events.hudOrder = 8

local me = Players.LocalPlayer
local INK = Color3.fromHex("#14213d")
local ORANGE = Color3.fromHex("#ff7a00")

-- The menu's data, kept between opens (the preview harness sets it).
Events.data = nil :: any
-- Your place on each board ("week"/"month"), nil when outside the top 100.
Events.rank = {} :: { [string]: number? }

-- "Sunday 7:00 PM" in the player's own time zone.
function Events.when(t: number): string
	local DT = (DateTime :: any)
	if DT and DT.fromUnixTimestamp then
		local ok, s = pcall(function()
			return DT.fromUnixTimestamp(math.floor(t)):FormatLocalTime("dddd h:mm A", "en-us")
		end)
		if ok and type(s) == "string" then
			return s
		end
	end
	local d = os.date("!*t", math.floor(t)) :: any
	local days = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
	local h = d.hour % 12
	return `{days[d.wday]} {if h == 0 then 12 else h}:{string.format("%02d", d.min)} {if d.hour < 12 then "AM" else "PM"}`
end

-- When a trophy was won, as a player reads it: "Week of Dec 7" for a week's key ("2026-12-07"),
-- "Nov 2026" for a month's ("2026-11").
local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
function Events.period(key: string): string
	local y, m, d = string.match(key or "", "^(%d+)-(%d+)-(%d+)$")
	if y then
		return `Week of {MONTHS[tonumber(m) :: number] or m} {tonumber(d)}`
	end
	local y2, m2 = string.match(key or "", "^(%d+)-(%d+)$")
	if y2 then
		return `{MONTHS[tonumber(m2) :: number] or m2} {y2}`
	end
	return key or ""
end

-- A theme's (or the month's) look and rules.
local function eventOf(period: string, data: any): any
	if period == "month" then
		local m = Defs.MONTH
		return { kind = "void", name = m.name, color = m.color, dark = m.dark, objectives = m.objectives, milestones = Defs.MONTH_MILESTONES, ranks = Defs.MONTH_RANKS, steps = Defs.MONTH_STEP_POINTS, extra = nil, title = nil, aura = nil }
	end
	local th = Defs.theme(data and data.theme or "") or Defs.themeAt(os.time())
	return { kind = th.id, name = th.name, color = th.color, dark = th.dark, objectives = th.objectives, milestones = Defs.WEEK_MILESTONES, ranks = Defs.WEEK_RANKS, steps = Defs.STEP_POINTS, extra = Defs.EXTRA, title = th.title, aura = th.auraName, theme = th }
end

-- What a reward-track stop gives: { kind, icon, text } for its picture and label.
function Events.prize(m: any, ev: any): { kind: string, icon: string, text: string }
	local g = m.gift
	if g and g.rolls then
		return { kind = "rolls", icon = "🎲", text = `{g.rolls} Rolls` }
	elseif g and g.bucks then
		return { kind = "bucks", icon = "💎", text = `{g.bucks} Gems` }
	elseif g and g.crate then
		local name = string.upper(string.sub(g.crate, 1, 1)) .. string.sub(g.crate, 2)
		return { kind = `crate:{g.crate}`, icon = "📦", text = `{name} Crate` }
	elseif g and g.potion then
		local name = string.upper(string.sub(g.potion, 1, 1)) .. string.sub(g.potion, 2)
		return { kind = `potion:{g.potion}`, icon = "🧪", text = `{name} Potion` }
	elseif m.title then
		local t = if m.title == "theme" then ev.title else m.title
		return { kind = "title", icon = t, text = `{t} title` }
	elseif m.aura then
		return { kind = "aura", icon = "✨", text = `{ev.aura} aura` }
	elseif m.car then
		local car = Defs.MONTH.car
		return { kind = if car then `car:{car.id}` else "car", icon = "🚗", text = if car then car.name else "Event car" }
	end
	return { kind = "", icon = "🎁", text = "" }
end

-- How wide the row of prize stops is.
local STOPS_W = 850
-- Where a long one-word title breaks, to be read inside its small tag.
local BREAKS = { THUNDERSTRUCK = "THUNDER\nSTRUCK" }

-- A prize's picture: RewardPic's exact item, a title's own name tag, or the aura's glow.
local function prizePic(p: any, ev: any, parent: Instance, size: number, at: UDim2, z: number): GuiObject
	if p.kind == "title" then
		local tag = Ui.new("Frame", { Name = "Title", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, 36), BackgroundColor3 = Color3.fromHex(ev.color), ZIndex = z, Parent = parent }, {
			Ui.corner(12),
			Ui.stroke(2, INK),
		})
		-- The title's words fitted inside the tag with room at both ends: two words go on two lines
		-- when that lets them be bigger.
		local words = string.upper(p.icon)
		local room = size - 14
		local one = Ui.fitSize(words, 22, room, 8)
		local twoText = BREAKS[words] or string.gsub(words, " ", "\n", 1)
		local two = if twoText ~= words then Ui.fitSize(twoText, 19, room, 8) else 0
		if two > one then
			words, one = twoText, two
			tag.Size = UDim2.fromOffset(size, 48)
		end
		-- (The label's box keeps the room round them: on a phone Ui.crisp grows words to fill it.)
		Ui.text({ Text = words, TextSize = one, Stroke = 1.5, StrokeColor = INK, Size = UDim2.new(1, -10, 1, -8), Position = UDim2.fromOffset(5, 4), ZIndex = z + 1, Parent = tag })
		return tag
	elseif p.kind == "aura" then
		local ring = Ui.new("Frame", { Name = "Aura", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.fromHex(ev.color), BackgroundTransparency = 0.15, ZIndex = z, Parent = parent }, {
			Ui.round(),
			Ui.new("UIGradient", { Color = ColorSequence.new(Color3.fromHex(ev.color), Color3.fromHex(ev.dark)), Rotation = 90 }),
		})
		Ui.text({ Text = "✨", TextSize = math.floor(size * 0.62), Size = UDim2.fromScale(1, 1), ZIndex = z + 1, Parent = ring })
		Motion.loop(ring, function(t: number)
			ring.Rotation = 8 * math.sin(t * 2)
		end)
		return ring
	elseif string.sub(p.kind, 1, 4) == "car:" then
		-- The car itself, as the garage draws it.
		local ok, vp = pcall(function()
			local Thumb = require(script.Parent.Parent.Thumb) :: any
			return Thumb.car(string.sub(p.kind, 5), UDim2.fromOffset(size, size), { color = "#2a0b4a" })
		end)
		if ok and vp then
			vp.AnchorPoint = Vector2.new(0.5, 0.5)
			vp.Position = at
			vp.ZIndex = z
			vp.Parent = parent
			return vp
		end
	end
	return RewardPic.draw(p.kind, p.icon, parent, size, at, z)
end

-- The coloured banner: the trophy, the event's name and end time, your points and rank.
local function hero(parent: Instance, ev: any, points: number, ends: number, place: number?, order: number)
	local h = Ui.new("Frame", { Name = "Hero", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 132), BackgroundColor3 = Ui.WHITE, Parent = parent }, {
		Ui.corner(18),
		Ui.stroke(3, INK),
		Ui.new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex(ev.color)), ColorSequenceKeypoint.new(0.55, Color3.fromHex(ev.color):Lerp(Color3.fromHex(ev.dark), 0.6)), ColorSequenceKeypoint.new(1, Color3.fromHex(ev.dark)) }), Rotation = 0 }),
	})
	h:SetAttribute("Flat", true)
	TrophyPic.draw(h, ev.kind, 4, 112, UDim2.fromOffset(68, 66), { tile = true, z = 3 })
	Ui.text({ Name = "Name", Text = string.upper(ev.name), TextSize = if #ev.name > 18 then 30 else 38, Stroke = 3, StrokeColor = INK, Shadow = 3, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(136, 14), Size = UDim2.new(1, -136 - 210, 0, 46), ZIndex = 3, Parent = h })
	local endsText = `⏳ Ends {Events.when(ends)}`
	local pill = Ui.new("Frame", { Name = "Ends", Position = UDim2.fromOffset(136, 70), Size = UDim2.fromOffset(math.ceil(Ui.textWidth(endsText, 19)) + 28, 38), BackgroundColor3 = Ui.BLACK, BackgroundTransparency = 0.6, ZIndex = 3, Parent = h }, { Ui.round() })
	Ui.text({ Text = endsText, Body = true, Weight = "heavy", TextSize = 19, TextColor3 = Color3.fromHex("#ffe2b8"), Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = pill })
	-- Points and rank on a soft glass card at the right.
	local box = Ui.new("Frame", { Name = "Points", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(190, 102), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.85, ZIndex = 3, Parent = h }, { Ui.corner(16) })
	Ui.text({ Name = "Value", Text = Ui.commas(points), TextSize = 44, Stroke = 3, StrokeColor = INK, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 50), ZIndex = 4, Parent = box })
	Ui.text({ Name = "Rank", Text = if place then `Your rank #{place}` elseif points > 0 then "Outside top 100" else "Not ranked yet", Body = true, Weight = "heavy", TextSize = 19, TextColor3 = Color3.fromHex("#ffe2b8"), TextWrapped = true, Position = UDim2.fromOffset(6, 60), Size = UDim2.new(1, -12, 0, 30), ZIndex = 4, Parent = box })
end

-- The reward track: a stop for every milestone, filled up to your points.
local function track(parent: Instance, ev: any, points: number, paid: { number }, order: number)
	local card = Ui.new("Frame", { Name = "Track", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 142), BackgroundColor3 = Ui.WHITE, Parent = parent }, {
		Ui.corner(18),
		Ui.stroke(3, Ui.EDGE),
	})
	local list = ev.milestones
	local n = #list
	local reached = {}
	for _, i in paid do
		reached[i] = true
	end
	for i, m in list do
		if points >= m.at then
			reached[i] = true
		end
	end
	-- Stops sit at equal steps; the fill runs between them by points.
	local fill = 0
	for i, m in list do
		local prev = if i == 1 then 0 else list[i - 1].at
		if points >= m.at then
			fill = i
		elseif points > prev then
			fill = (i - 1) + (points - prev) / (m.at - prev)
			break
		else
			break
		end
	end
	local x0, x1 = 1 / (2 * n), 1 - 1 / (2 * n)
	local bar = Ui.new("Frame", { Name = "Bar", Position = UDim2.new(x0, 0, 0, 37), Size = UDim2.new(x1 - x0, 0, 0, 14), BackgroundColor3 = Color3.fromHex("#dfe8f5"), ZIndex = 2, Parent = card }, { Ui.round() })
	local share = math.clamp((fill - 1) / math.max(1, n - 1), 0, 1)
	if fill > 0 and fill < 1 then
		share = 0
	end
	local f = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(share, 1), BackgroundColor3 = Ui.WHITE, ZIndex = 2, Parent = bar }, {
		Ui.round(),
		Ui.new("UIGradient", { Color = ColorSequence.new(Color3.fromHex("#ffb020"), Color3.fromHex(ev.color)) }),
	})
	local _ = f
	for i, m in list do
		local p = Events.prize(m, ev)
		local cx = UDim2.new((i - 0.5) / n, 0, 0, 44)
		local got = reached[i] == true
		-- (A title's tile is wide, so its name tag is big enough to read on a phone.)
		local wide = if p.kind == "title" then math.min(100, math.floor(STOPS_W / n) - 8) else 62
		local tile = Ui.new("Frame", { Name = `Stop{i}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = cx, Size = UDim2.fromOffset(wide, 62), BackgroundColor3 = if got then Color3.fromHex("#8ef05c") else Ui.WHITE, ZIndex = 3, Parent = card }, {
			Ui.corner(16),
			Ui.stroke(3, if got then INK else Ui.EDGE),
			if got then Ui.gradient("#8ef05c", "#2fae35") else Ui.gradient("#ffffff", "#e9f0fa"),
		})
		prizePic(p, ev, tile, if p.kind == "title" then wide - 12 elseif string.sub(p.kind, 1, 4) == "car:" then 60 else 46, UDim2.fromScale(0.5, 0.5), 4)
		if got then
			local tick = Ui.new("Frame", { Name = "Tick", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = Color3.fromHex("#2fae35"), ZIndex = 6, Parent = tile }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
			Ui.text({ Text = "✓", TextSize = 16, Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = tick })
		end
		local w = UDim2.new(1 / n, -6, 0, 24)
		Ui.text({ Name = "What", Text = p.text, Body = true, Weight = "heavy", TextSize = Ui.fitSize(p.text, 17, STOPS_W / n - 8, 12, Ui.HEAVY_ENUM), TextColor3 = Ui.INK, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new((i - 0.5) / n, 0, 0, 80), Size = w, ZIndex = 3, Parent = card })
		Ui.text({ Name = "At", Text = `{Ui.commas(m.at)} pts`, TextSize = 17, TextColor3 = if got then Color3.fromHex("#2fae35") else ORANGE, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new((i - 0.5) / n, 0, 0, 106), Size = w, ZIndex = 3, Parent = card })
	end
end

-- The top-100 prizes: the trophy at each grade and its gems.
local function prizes(parent: Instance, ev: any, order: number)
	local row = Ui.new("Frame", { Name = "Prizes", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 96), BackgroundColor3 = Color3.fromHex("#fff6e5"), Parent = parent }, {
		Ui.corner(18),
		Ui.stroke(3, Color3.fromHex("#ffc46b")),
	})
	Ui.text({ Name = "Head", Text = "TOP 100 WIN A TROPHY", TextSize = 22, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(0, 150, 1, 0), TextWrapped = true, Parent = row })
	local places = { "#1", "#2-3", "#4-10", "#11-100" }
	local holder = Ui.new("Frame", { Name = "Grades", Position = UDim2.fromOffset(176, 8), Size = UDim2.new(1, -186, 1, -16), BackgroundTransparency = 1, Parent = row }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalFlex = Enum.UIFlexAlignment.Fill, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	holder:SetAttribute("Flat", true)
	for i, r in ev.ranks do
		local chip = Ui.new("Frame", { Name = `Place{i}`, LayoutOrder = i, Size = UDim2.new(0.25, -6, 1, 0), BackgroundColor3 = Ui.WHITE, Parent = holder }, { Ui.corner(14), Ui.stroke(2, Ui.EDGE) })
		TrophyPic.draw(chip, ev.kind, r.grade, 68, UDim2.new(0, 38, 0.5, 0), { z = 3 })
		Ui.text({ Name = "Place", Text = places[i], TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(76, 8), Size = UDim2.new(1, -80, 0, 26), Parent = chip })
		local gems = Ui.new("Frame", { Name = "Gems", Position = UDim2.fromOffset(76, 40), Size = UDim2.new(1, -80, 0, 28), BackgroundTransparency = 1, Parent = chip })
		RewardPic.draw("bucks", "💎", gems, 24, UDim2.new(0, 12, 0.5, 0), 3)
		Ui.text({ Text = Ui.commas(r.bucks), TextSize = 20, TextColor3 = Color3.fromHex("#1565c0"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -28, 1, 0), Parent = gems })
	end
end

-- Where each objective gets done: Go takes you there (or opens the menu it's done in) and says
-- what to do, so no goal leaves a player wondering where to start. toTab switches the Events
-- menu's own tab (the month's "weekly events" goal goes to This Week).
function Events.go(ctx: any, stat: string, toTab: (string) -> ())
	local Goals = require(script.Parent.Parent.Goals) :: any
	local function hub(kind: string?)
		ctx.close()
		local HubEvents = require(script.Parent.Parent.HubEvents) :: any
		HubEvents.join(kind)
	end
	if stat == "wins" then
		ctx.open("race", "quick")
	elseif stat == "winCars" then
		ctx.open("race", "quick")
		ctx.toast("🚗 Win in a car you haven't won in this week. Switch cars in your garage!")
	elseif stat == "eventWins" then
		ctx.open("race", "event")
	elseif stat == "bossRaces" or stat == "bossWins" then
		ctx.open("race", "boss")
	elseif stat == "trials" then
		Goals.goTo(ctx, "trialsDone")
	elseif stat == "stuntRuns" then
		Goals.warpThen(ctx, "place:stuntpark", "the Stunt Park", "🛹 Jump the ramps, loop the loop and drift the ring. Every run you land counts!")
	elseif stat == "bigStunts" or stat == "soccerGoals" then
		Goals.goTo(ctx, stat)
	elseif stat == "driftSec" then
		Goals.warpThen(ctx, "place:stuntpark", "the Stunt Park", "💨 Hold Space (R1, or DRIFT on a phone) while you turn. Try the drift ring!")
	elseif stat == "miles" then
		ctx.close()
		ctx.toast("🛣️ Every mile you drive counts, anywhere in the world. Press V to call your car!")
	elseif stat == "hubEvents" then
		hub(nil)
	elseif stat == "hubGP" then
		hub("race")
	elseif stat == "snowHits" then
		hub("snow")
	elseif stat == "meetVotes" then
		hub("meet")
	elseif stat == "visits" or stat == "ratings" then
		ctx.open("friends", "towns")
		ctx.toast(if stat == "visits" then "🏠 Pick a town and tap Visit. Each new town counts once a day!" else "🌟 Visit a town, then give it stars!")
	elseif stat == "collects" then
		Goals.warpThen(ctx, "home", "My Town", "💰 Tap the coin bubbles over your businesses to collect.")
	elseif stat == "luckyRolls" then
		ctx.open("roll")
	elseif stat == "crates" then
		ctx.open("crates")
	elseif stat == "upgrades" then
		Goals.goTo(ctx, "upgrades")
	elseif stat == "dailyGoals" then
		ctx.open("goals")
	elseif stat == "dailySpins" then
		ctx.open("daily")
	elseif stat == "weeks2k" then
		toTab("week")
	else
		ctx.open("race")
	end
end

-- The largest text size (from 21 down) that fits w on one line, else on two lines; and whether
-- it wraps. (So "Hit players 20 times in the Hub fight" never runs under the points.)
-- (Measured in the body face it's drawn in.)
local function fit(text: string, w: number): (number, boolean)
	for size = 21, 17, -1 do
		if Ui.textWidth(text, size, Ui.HEAVY_ENUM) <= w - 2 then
			return size, false
		end
	end
	for size = 19, 15, -1 do
		if Ui.textWidth(text, size, Ui.HEAVY_ENUM) <= w * 1.8 then
			return size, true
		end
	end
	return 15, true
end

local OBJ_H = 96
local RIGHT = 104 -- the points and Go column

-- One objective: its picture, what to do next, the steps done and the count, the points the next
-- step pays and Go.
local function objective(parent: Instance, ev: any, obj: any, n: number, order: number, width: number, go: (() -> ())?)
	local done, nextAt = Defs.progress(obj, n, ev.steps, ev.extra)
	local steps = #obj.steps
	local finished = done == steps
	local card = Ui.new("Frame", { Name = obj.id, LayoutOrder = order, BackgroundColor3 = Ui.WHITE, Parent = parent }, {
		Ui.corner(16),
		Ui.stroke(3, if finished then Color3.fromHex("#8ed96b") else Ui.EDGE),
	})
	local icon = Ui.new("Frame", { Name = "Icon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(58, 58), BackgroundColor3 = Color3.fromHex("#fff1dc"), Parent = card }, { Ui.corner(14) })
	Ui.text({ Text = obj.icon, TextSize = 34, Size = UDim2.fromScale(1, 1), Parent = icon })
	local what = Defs.text(obj, n)
	local textW = width - 82 - RIGHT - 6
	local size, wraps = fit(what, textW)
	Ui.text({ Name = "What", Text = what, Body = true, Weight = "heavy", TextSize = size, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, TextWrapped = wraps, TextTruncate = if wraps then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd, LineHeight = 0.95, Position = UDim2.fromOffset(82, 8), Size = UDim2.new(1, -82 - RIGHT - 6, 0, 46), Parent = card })
	-- The steps: one pill each, filled when done, then the count.
	local COUNT_W = 70
	local pills = Ui.new("Frame", { Name = "Steps", Position = UDim2.fromOffset(82, 64), Size = UDim2.new(1, -82 - RIGHT - COUNT_W - 6, 0, 14), BackgroundTransparency = 1, Parent = card }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalFlex = Enum.UIFlexAlignment.Fill, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	pills:SetAttribute("Flat", true)
	for i = 1, steps do
		local on = i <= done
		Ui.new("Frame", { Name = `Step{i}`, LayoutOrder = i, Size = UDim2.new(1 / steps, -5, 1, 0), BackgroundColor3 = if on then Ui.WHITE else Color3.fromHex("#dfe8f5"), Parent = pills }, {
			Ui.round(),
			if on then Ui.new("UIGradient", { Color = ColorSequence.new(Color3.fromHex("#ffb020"), Color3.fromHex(ev.color)) }) else nil,
		})
	end
	local count = if nextAt then `{Ui.commas(math.floor(n))}/{Ui.commas(nextAt)}` elseif ev.extra then Ui.commas(math.floor(n)) else "DONE"
	Ui.text({ Name = "Count", Text = count, Body = true, Weight = "heavy", TextSize = 17, TextColor3 = if finished then Color3.fromHex("#2fae35") else Ui.INK, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -RIGHT - 4, 0, 71), Size = UDim2.fromOffset(COUNT_W - 4, 22), Parent = card })
	-- The points the next step pays (+5 each once every step is done), and Go.
	local pts = if nextAt then ev.steps[done + 1] or 0 else ev.extra
	local showGo = go ~= nil and (pts ~= nil)
	Ui.text({ Name = "Pays", Text = if pts then `+{pts}` else "✓", TextSize = if pts then 28 else 34, TextColor3 = if pts then ORANGE else Color3.fromHex("#2fae35"), Stroke = 2, StrokeColor = INK, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(1, if showGo then 0 else 0.5), Position = if showGo then UDim2.new(1, -12, 0, 6) else UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(RIGHT - 16, 32), Parent = card })
	if showGo and go then
		Ui.buy({ Name = "Go", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -10), Size = UDim2.fromOffset(RIGHT - 16, 40), Parent = card }, "Go", "garage", go, 20)
	end
end

local function objectives(parent: Instance, ev: any, counts: { [string]: number }, order: number, ctx: any, toTab: (string) -> ())
	local rows = math.ceil(#ev.objectives / 2)
	local grid = Ui.new("Frame", { Name = "Objectives", LayoutOrder = order, Size = UDim2.new(1, 0, 0, rows * (OBJ_H + 10) - 10), BackgroundTransparency = 1, Parent = parent }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.new(0.5, -6, 0, OBJ_H), CellPadding = UDim2.fromOffset(12, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	grid:SetAttribute("Flat", true)
	-- (A card's width in the HUD's units, for fitting each line: the menu is 900 wide, or the
	-- screen less 200 when that's narrower (Ui.panel); then the sheet's and list's padding.)
	local cam = workspace.CurrentCamera
	local scale = ctx.gui:FindFirstChildOfClass("UIScale") :: UIScale?
	local vw = if cam and cam.ViewportSize.X > 100 then cam.ViewportSize.X else 1280
	local panelW = math.clamp(vw / (if scale then scale.Scale else 1) - 200, 600, 900)
	local width = math.floor((panelW - 28 - 14 - 12) / 2)
	for i, obj in ev.objectives do
		-- "Play on # different days" happens by itself: no Go.
		local go = if obj.stat == "days" then nil else function()
			Events.go(ctx, obj.stat, toTab)
		end
		objective(grid, ev, obj, counts[obj.stat] or 0, i, width, go)
	end
end

-- A heading line inside the list.
local function heading(parent: Instance, text: string, order: number)
	Ui.text({ Name = "Heading", Text = text, TextSize = 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 30), Parent = parent })
end

-- This Week or This Month.
local function drawEvent(list: Instance, period: string, data: any, ctx: any, toTab: (string) -> ())
	local ev = eventOf(period, data)
	local part = if period == "month" then data.m else data.w
	local ends = if period == "month" then data.monthEnds else data.weekEnds
	hero(list, ev, part.points or 0, ends, Events.rank[period], 1)
	track(list, ev, part.points or 0, part.paid or {}, 2)
	if period == "month" then
		Ui.text({ Name = "Hint", Text = "🔥 Every weekly event point counts here too", Body = true, Weight = "heavy", TextSize = 19, TextColor3 = Ui.INK, LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 28), Parent = list })
	end
	prizes(list, ev, 4)
	heading(list, if period == "month" then "MONTH GOALS" else "THIS WEEK'S GOALS", 5)
	objectives(list, ev, part.counts or {}, 6, ctx, toTab)
end

-- My Trophies: titles to pick and every trophy won (tap one to show it off).
local function drawTrophies(list: Instance, data: any, equip: (any, any) -> ())
	local titles = table.clone(data.titles or {})
	if data.champ and not table.find(titles, data.champ) then
		table.insert(titles, data.champ)
	end
	heading(list, "MY TITLE", 1)
	local row = Ui.new("Frame", { Name = "Titles", LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 52), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = list }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	row:SetAttribute("Flat", true)
	if #titles == 0 then
		Ui.text({ Text = "Reach 500 points in a weekly event to earn its title", Body = true, Weight = "heavy", TextSize = 19, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 40), Parent = row })
	else
		local items = { { id = "", label = "None" } }
		for _, t in titles do
			table.insert(items, { id = t, label = t })
		end
		for i, it in items do
			local on = (data.title or "") == it.id
			local w = math.ceil(Ui.textWidth(it.label, 20)) + 36
			Ui.button({ Name = `Title{i}`, LayoutOrder = i, Size = UDim2.fromOffset(w, 48), Parent = row }, if on then "gold" else "white", function()
				equip(data.trophy, it.id)
			end, { text = it.label, textSize = 20, textColor = Ui.INK })
		end
	end
	heading(list, "MY TROPHIES", 3)
	local won = data.trophies or {}
	if #won == 0 then
		local th = Defs.theme(data.theme or "") or Defs.themeAt(os.time())
		local empty = Ui.new("Frame", { Name = "Empty", LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 190), BackgroundColor3 = Ui.WHITE, Parent = list }, { Ui.corner(18), Ui.stroke(3, Ui.EDGE) })
		for g = 1, 4 do
			TrophyPic.draw(empty, th.id, g, 104, UDim2.new((g - 0.5) / 4, 0, 0, 66), { z = 3 })
		end
		Ui.text({ Text = "Finish in the top 100 of an event to win one", TextSize = 22, TextColor3 = Ui.INK, Position = UDim2.fromOffset(0, 130), Size = UDim2.new(1, 0, 0, 40), Parent = empty })
		return
	end
	local grid = Ui.new("Frame", { Name = "Won", LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = list }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(196, 230), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	grid:SetAttribute("Flat", true)
	-- Newest first.
	for i = #won, 1, -1 do
		local tr = won[i]
		local on = data.trophy == i
		local light = TrophyPic.colors(tr.k)
		local _, face = Ui.button({ Name = `Won{i}`, LayoutOrder = #won - i + 1, Size = UDim2.fromOffset(196, 230), Parent = grid }, "white", function()
			equip(if on then nil else i, data.title)
		end, { radius = 18 })
		if on then
			local st = face:FindFirstChildOfClass("UIStroke") or Ui.stroke(4, Color3.fromHex(light))
			st.Color = Color3.fromHex(light)
			st.Thickness = 4
			st.Transparency = 0
			st.Parent = face
		end
		-- (Trophy, name and place centred up and down in the card: they sat 10 px high.)
		TrophyPic.draw(face, tr.k, tr.g, 140, UDim2.new(0.5, 0, 0, 90), { tile = true, z = 4 })
		Ui.text({ Name = "Name", Text = Defs.trophyName(tr.k, tr.g), TextSize = 19, TextColor3 = Ui.INK, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(6, 166), Size = UDim2.new(1, -12, 0, 24), ZIndex = 4, Parent = face })
		Ui.text({ Name = "Place", Text = if tr.p and tr.p > 0 then `#{tr.p}  {Events.period(tr.at)}` else Events.period(tr.at), Body = true, Weight = "heavy", TextSize = 17, TextColor3 = Ui.MUTED, Position = UDim2.fromOffset(6, 190), Size = UDim2.new(1, -12, 0, 22), ZIndex = 4, Parent = face })
		if on then
			local tag = Ui.new("Frame", { Name = "Shown", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(110, 28), BackgroundColor3 = Color3.fromHex("#2fae35"), ZIndex = 6, Parent = face }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
			Ui.text({ Text = "SHOWING", TextSize = 17, Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = tag })
		end
	end
end

local WHY = {
	["not loaded"] = "Still loading your events. Try again in a moment.",
	["no such trophy"] = "That trophy isn't yours.",
	["no such title"] = "That title isn't yours yet.",
}

function Events.open(ctx: any, arg: any?): Instance
	local overlay, _, body = Ui.panel(ctx.gui, "Events", { width = 900, height = 680, onClose = ctx.close })
	local tab = if arg == "month" or arg == "trophies" then arg else "week"
	local list = Ui.scroller({ Name = "List", Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 1, -60), Parent = body })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = list })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 12), Parent = list })
	local tabs: Instance? = nil
	local redraw: () -> ()
	local busy = false
	local function equip(trophy: any, title: any)
		if busy then
			return
		end
		busy = true
		local ok, got = Remote.social("eventEquip", { trophy = trophy, title = title }, true)
		busy = false
		if not overlay.Parent then
			return
		end
		if not ok or type(got) ~= "table" then
			ctx.toast(WHY[got] or "That didn't work. Try again.")
			return
		end
		UIMotion.playSfx("reward")
		Events.data = got
		redraw()
	end
	redraw = function()
		if tabs then
			tabs:Destroy()
		end
		tabs = Ui.seg(body, { Name = "Tabs", Size = UDim2.new(1, 0, 0, 50), TextSize = 20 }, {
			{ id = "week", label = "🔥 This Week" },
			{ id = "month", label = "👑 This Month" },
			{ id = "trophies", label = "🏆 My Trophies" },
		}, tab, function(id: string)
			tab = id
			redraw()
		end)
		for _, c in list:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		list.CanvasPosition = Vector2.zero
		local data = Events.data
		if not data then
			Ui.text({ Name = "Loading", Text = "Loading the events…", Body = true, TextSize = 20, TextColor3 = Ui.MUTED, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 60), Parent = list })
			return
		end
		if tab == "trophies" then
			drawTrophies(list, data, equip)
		else
			drawEvent(list, tab, data, ctx, function(id: string)
				tab = id
				redraw()
			end)
		end
	end
	redraw()
	-- Fresh numbers and both ranks.
	task.spawn(function()
		local ok, got = Remote.social("events", nil, true)
		if ok and type(got) == "table" then
			Events.data = got
		end
		for _, period in { "week", "month" } do
			local okB, board = Remote.social("eventBoard", { period = period }, true)
			if okB and type(board) == "table" then
				local place = nil
				for i, r in board.rows or {} do
					if r.id == me.UserId then
						place = i
						break
					end
				end
				Events.rank[period] = place
			end
		end
		if overlay.Parent then
			redraw()
		end
	end)
	return overlay
end

-- The 🏆 key in the top-right row (after the tutorial), with a badge while a won trophy waits to
-- be seen.
function Events.hudButton(row: Instance, ctx: any): (any) -> ()
	local slot, face, icon = Ui.hudTile(row, "Events", Events.hudOrder, "🏆", function()
		ctx.open("events")
	end)
	slot.Visible = false
	face:SetAttribute("Tip", "Events")
	local badge, badgeText = Ui.badge(face)
	Ui.setText(badgeText, "!")
	local lbl = icon :: TextLabel
	Motion.loop(face, function(t: number)
		local k = t % 4
		lbl.Rotation = if badge.Visible and k < 0.6 then 14 * math.sin(k * 22) * (1 - k / 0.6) else 0
	end)
	return function(s: any)
		slot.Visible = (s.tutorial or 99) >= require(ReplicatedStorage.Shared.Tutorial).DONE
		local d = Events.data
		badge.Visible = slot.Visible and d ~= nil and #(d.reveal or {}) > 0
	end
end

return Events
