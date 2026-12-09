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
local Icons = require(script.Parent.Parent.Icons) :: any
local Crates = require(script.Parent.Parent.Crates) :: any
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

-- Potion glows (shared/RollOdds potion ids).
local POTION_GLOW = { lucky = "#3ddc84", super = "#b06bff", mega = "#ff4fa3", miracle = "#ffd23f" }

-- A part's picture, size px square, centred on `at`: the game's own baked coin/gem/parts/fuel art
-- (Icons.picture), the Crate Depot's crate, a glowing potion, or the emoji. (Roblox has no 🪙.)
local function picture(kind: string, icon: string, parent: Instance, size: number, at: UDim2, z: number): GuiObject
	local holder = Ui.new("Frame", { Name = "Pic", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = z, Parent = parent })
	local base = string.match(kind, "^(%a+)")
	local id = string.match(kind, ":(%a+)$")
	if kind == "coin" or kind == "bucks" or kind == "parts" or kind == "fuel" then
		local img = Icons.picture(kind, holder, size)
		img.Position = UDim2.fromScale(0, 0)
		for _, d in (img :: Instance):GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = z
			end
		end
		img.ZIndex = z
	elseif kind == "bigcoin" then
		-- A stack: three baked coins, fanned.
		for i, off in { { -0.22, 0.12 }, { 0.22, 0.12 }, { 0, -0.1 } } do
			local c = Icons.picture("coin", holder, math.floor(size * 0.72))
			c.AnchorPoint = Vector2.new(0.5, 0.5)
			c.Position = UDim2.fromScale(0.5 + off[1], 0.5 + off[2])
			c.ZIndex = z + i
		end
	elseif base == "crate" and id then
		local w = math.floor(size * 0.86)
		local crate = Crates.crateIcon(holder, id, w, math.floor(w * 0.8), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55) })
		if crate then
			for _, d in crate:GetDescendants() do
				if d:IsA("GuiObject") then
					d.ZIndex = z + 1
				end
			end
			crate.ZIndex = z
		else
			Ui.text({ Text = icon, TextSize = size * 0.9, Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = holder })
		end
	elseif base == "potion" then
		local glow = Color3.fromHex(POTION_GLOW[id or ""] or "#3ddc84")
		Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.92, 0.92), BackgroundColor3 = glow, BackgroundTransparency = 0.35, ZIndex = z, Parent = holder }, {
			Ui.round(),
			Ui.stroke(3, INK),
		})
		Ui.text({ Text = icon, TextSize = size * 0.66, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Rotation = -12, ZIndex = z + 1, Parent = holder })
	else
		Ui.text({ Text = icon, TextSize = size * 0.9, Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = holder })
	end
	return holder
end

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
	local claim: () -> ()
	local function drawTile(step: number, state: string, first: boolean)
		local big = Shared.GIFTS[step].big == true
		local colors = if state == "done" then "loginDone" elseif state == "today" then "loginToday" elseif big then "loginBig" else "loginLater"
		local w = if big then 1.5 else 1
		-- Every card the same height; today's stands out by colour, its glow and its bobbing prize.
		local holder = Ui.new("Frame", { Name = `Day{step}`, LayoutOrder = step, Size = UDim2.new(w / UNITS, -10 * 6 / UNITS, 1, -14), BackgroundTransparency = 1, Parent = row })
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
		local light = state == "later" and not big
		local ink = if light then INK else Ui.WHITE
		Ui.text({ Name = "Day", Text = `DAY {step}`, TextSize = 24, TextColor3 = ink, Stroke = if light then nil else 2, StrokeColor = INK, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 28), ZIndex = 3, Parent = face })
		local chips = Shared.chips(step, level)
		local main = chips[1]
		-- The main prize: a big picture with its amount right under it.
		local picSize = if big then 76 else 64
		local pic = picture(main.kind, main.icon, face, picSize, UDim2.new(0.5, 0, 0, 44 + picSize / 2), 3)
		Ui.text({ Name = "Amount", Text = main.text, TextSize = 26, TextColor3 = ink, Stroke = if light then nil else 2, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 48 + picSize), Size = UDim2.new(1, -6, 0, 28), ZIndex = 4, Parent = face })
		-- The rest: small picture + amount, one per line along the bottom.
		local rest = {}
		for i = 2, #chips do
			table.insert(rest, chips[i])
		end
		for i, c in rest do
			local line = Ui.new("Frame", { Name = `Line{i}`, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10 - 28 * (#rest - i)), Size = UDim2.new(1, -6, 0, 26), BackgroundTransparency = 1, ZIndex = 3, Parent = face })
			local label = Ui.text({ Text = c.text, TextSize = 22, TextColor3 = ink, Stroke = if light then nil else 2, StrokeColor = INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0.5, -2, 0, 0), Size = UDim2.new(0.5, 2, 1, 0), ZIndex = 4, Parent = line })
			local _ = label
			picture(c.kind, c.icon, line, 24, UDim2.new(0.5, -16, 0.5, 0), 4)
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
			Ui.text({ Name = "Tick", Text = "✔", TextSize = 64, TextColor3 = Ui.WHITE, Stroke = 4, StrokeColor = Color3.fromHex("#1d6b22"), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 44 + picSize / 2), Size = UDim2.fromOffset(80, 70), ZIndex = 8, Parent = face })
		elseif today then
			-- The prize bobs and tilts; the card itself stays put (no fighting the press).
			local home = pic.Position
			Motion.loop(pic, function(t: number)
				pic.Position = home + UDim2.fromOffset(0, -4 * math.abs(math.sin(t * 2.6)))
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
