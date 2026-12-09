--!strict
-- Daily Rewards: the 7-day login streak (gifts and rules in shared/LoginRewards, the streak kept
-- by server/LoginRewards). Seven big tiles in a row: days already taken are green with a tick,
-- today's is gold and wiggles, Day 7 is the purple prize. One big CLAIM! button, then a countdown
-- to tomorrow's. The 📅 button in the HUD's top-right row opens it, with a badge while today's
-- reward waits; client/Popups/LoginRewards opens it by itself on the first login of the day.
-- Kegan's rules: big bold words, big icons, few words.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local Motion = require(script.Parent.Parent.Motion)
local UIMotion = require(script.Parent.Parent.UIMotion) :: any
local Juice = require(script.Parent.Parent.Juice) :: any
local Shared = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LoginRewards")) :: any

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

function Login.open(ctx: any, arg: any?): Instance
	local overlay, sheet, body = Ui.panel(ctx.gui, "Daily Rewards", { width = 780, height = 500, onClose = ctx.close })

	-- 🔥 N DAYS IN A ROW
	local streak = Ui.text({ Name = "Streak", Text = "", TextSize = 30, TextColor3 = Color3.fromHex("#ff7a00"), Stroke = 2.5, StrokeColor = INK, Shadow = 2, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 38), Parent = body })

	-- The seven days.
	local row = Ui.new("Frame", { Name = "Days", Position = UDim2.fromOffset(10, 56), Size = UDim2.new(1, -20, 0, 250), BackgroundTransparency = 1, Parent = body }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }),
	})
	row:SetAttribute("Flat", true)

	-- The button (CLAIM!) or the countdown in its place.
	local bottom = Ui.new("Frame", { Name = "Bottom", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(340, 70), BackgroundTransparency = 1, Parent = body })
	bottom:SetAttribute("Flat", true)
	local busy = false
	local tiles: { [number]: GuiObject } = {}
	local redraw: (first: boolean?) -> ()

	-- Width units: days 1-6 take 1, Day 7 takes 1.5.
	local UNITS = 6 + 1.5
	local function drawTile(step: number, state: string, first: boolean)
		local big = Shared.GIFTS[step].big == true
		local colors = if state == "done" then "loginDone" elseif state == "today" then "loginToday" elseif big then "loginBig" else "loginLater"
		local w = if big then 1.5 else 1
		local holder = Ui.new("Frame", { Name = `Day{step}`, LayoutOrder = step, Size = UDim2.new(w / UNITS, -10 * 6 / UNITS, 1, if state == "today" then 0 else -22), BackgroundTransparency = 1, Parent = row })
		holder:SetAttribute("Flat", true)
		local _, face = Ui.shadowed({ Name = "Tile", Size = UDim2.new(1, 0, 1, -6), Parent = holder }, { radius = 18, stroke = 3.5, drop = 6, colors = colors, class = "Frame" })
		face:SetAttribute("State", state)
		local light = state == "later" and not big
		local ink = if light then INK else Ui.WHITE
		Ui.text({ Name = "Day", Text = `DAY {step}`, TextSize = 24, TextColor3 = ink, Stroke = if light then nil else 2, StrokeColor = INK, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 28), ZIndex = 3, Parent = face })
		local chips = Shared.chips(step, level)
		local pic = Ui.text({ Name = "Pic", Text = if chips[1] then chips[1].icon else "🎁", TextSize = if big then 64 else 52, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromOffset(80, 70), ZIndex = 3, Parent = face })
		-- Under the picture: each part as icon + amount (no words).
		local lines = {}
		for i, c in chips do
			if c.text ~= "" then
				table.insert(lines, `{c.icon} {c.text}`)
			elseif i > 1 then
				table.insert(lines, c.icon)
			end
		end
		local n = math.min(#lines, 2)
		for i = 1, n do
			Ui.text({ Name = `Line{i}`, Text = if big and i == n and #lines > n then table.concat(lines, "  ", n) else lines[i], TextSize = 20, TextColor3 = ink, Stroke = if light then nil else 2, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10 - 24 * (n - i)), Size = UDim2.new(1, -6, 0, 24), ZIndex = 3, Parent = face })
		end
		if state == "done" then
			pic.TextTransparency = 0.6
			Ui.text({ Name = "Tick", Text = "✔", TextSize = 64, TextColor3 = Ui.WHITE, Stroke = 4, StrokeColor = Color3.fromHex("#1d6b22"), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromOffset(80, 70), ZIndex = 4, Parent = face })
		elseif state == "today" then
			Ui.shine(face, 2.5)
			local s = Motion.scaleOf(face)
			Motion.loop(face, function(t: number)
				s.Scale = 1 + 0.03 * math.sin(t * 4)
				pic.Rotation = 8 * math.sin(t * 3.2)
			end)
		end
		if big and state ~= "done" then
			Ui.text({ Name = "Star", Text = "⭐", TextSize = 26, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(30, 30), ZIndex = 5, Parent = face })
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

	local function claim()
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
			return
		end
		local step = tonumber(got.step) or 1
		local from = tiles[step]
		local at = if from then Juice.centerOf(from) else nil
		UIMotion.playSfx("reward")
		Juice.confetti(at, { count = if step == Shared.DAYS then 70 else 40, power = 0.8 })
		if step == Shared.DAYS then
			Juice.celebrate(3)
		end
		redraw()
		local tile = tiles[step]
		if tile then
			Motion.pop(tile, 0.35, 0.4)
			Juice.sparkles(tile)
			if type(got.items) == "table" then
				local bits = {}
				for _, it in got.items do
					table.insert(bits, `{it.icon} {it.text}`)
				end
				Juice.floatText(tile, table.concat(bits, "  "))
			end
		end
	end

	local lastDay = Shared.dayOf(Login.now())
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
		local rec = Login.record() or Shared.clean(nil)
		local v = Shared.view(rec, Shared.dayOf(Login.now()))
		Ui.setText(streak, if v.run >= 2 then `🔥 {v.run} DAYS IN A ROW` elseif v.run == 1 then "🔥 1 DAY" else "🔥 START YOUR STREAK!")
		for step = 1, Shared.DAYS do
			local state = if step <= v.done then "done" elseif step == v.step and not v.claimed then "today" else "later"
			drawTile(step, state, first == true)
		end
		if v.claimed then
			local pill = Ui.new("Frame", { Name = "Next", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#fff4d6"), Parent = bottom }, {
				Ui.corner(20),
				Ui.stroke(3.5, INK),
			})
			local clock = Ui.text({ Name = "Clock", Text = "", TextSize = 34, TextColor3 = INK, Size = UDim2.fromScale(1, 1), Parent = pill })
			Motion.loop(clock, function()
				local t = Login.now()
				Ui.setText(clock, `⏰ {hms(Shared.untilNext(t))}`)
				local d = Shared.dayOf(t)
				if d ~= lastDay then
					lastDay = d
					task.defer(redraw)
				end
			end)
		else
			local _, claimFace = Ui.buy({ Name = "Claim", Size = UDim2.fromScale(1, 1), Parent = bottom }, "CLAIM!", "green", claim, 38)
			Ui.shine(claimFace)
		end
	end

	redraw(true)
	-- (For the preview harness, whose attribute signals never fire.)
	Login.redrawOpen = function()
		redraw()
	end
	local conn = me:GetAttributeChangedSignal("Login"):Connect(function()
		if not busy then
			redraw()
		end
	end)
	overlay.Destroying:Connect(function()
		conn:Disconnect()
		if Login.after then
			Login.after()
		end
	end)
	return overlay
end

-- Run when the auto-opened menu closes (Popups/LoginRewards: the Daily Spin is next).
Login.after = nil :: (() -> ())?

-- The 📅 button in the top-right row, with a badge and a wiggle while today's reward waits.
function Login.hudButton(row: Instance, ctx: any): (any) -> ()
	local slot = Ui.new("Frame", { Name = "Login", Size = UDim2.fromOffset(40, 43), BackgroundTransparency = 1, LayoutOrder = Login.hudOrder, Visible = false, Parent = row })
	local _, face = Ui.button({ Name = "LoginButton", Position = UDim2.fromOffset(2.5, 5.5), Size = UDim2.fromOffset(35, 35), Parent = slot }, "loginToday", function()
		ctx.open("login")
	end, { radius = 12, stroke = 2.5, drop = 3, split = 0.5, flat = true })
	face:SetAttribute("Tip", "Daily Rewards")
	local icon = Ui.text({ Text = "📅", TextSize = 20, Size = UDim2.fromScale(1, 1), Parent = face })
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
