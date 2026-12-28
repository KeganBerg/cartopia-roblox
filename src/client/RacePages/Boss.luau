--!strict
-- The weekly boss page (shared/Bosses, server/Modes/Boss): this week's boss on a dark banner in
-- their colour with their car, title and words, the best-of-three series so far, the week's prize
-- (or "beaten" once it's yours), and the board of the week's fastest boss beats. Racing opens with
-- the boss's intro: the screen goes dark, thunder, BOSS RACE slams in, then their name and lines.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local data = require(Game.data) :: any
local venues = require(Game.scene_venues) :: any
local trial = require(Game.trial) :: any
local distance = require(Game.distance) :: any
local Bosses = require(Shared:WaitForChild("Bosses")) :: any
local Remote = require(script.Parent.Parent.Remote)
local Ui = require(script.Parent.Parent.Ui)
local Thumb = require(script.Parent.Parent.Thumb)
local CarStand = require(script.Parent.Parent.CarStand)
local DragStrip = require(script.Parent.Parent.DragStrip)
local RewardPic = require(script.Parent.Parent.RewardPic) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

-- What a won series opens (server: an "arcade:" crate, game/cups freeCrateOf).
local CRATE = "gold"
local Boss = {}
Boss.id = "boss"
Boss.title = "Weekly Boss"

local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#e53935")
local MEDAL = { "🥇", "🥈", "🥉" }

-- The last page read (the series), so the intro knows whether a series is starting.
Boss.last = nil :: any

function Boss.chip(_s: any): string
	return `⏳ {trial.shortLeft(data.msToNextWeek())}`
end

local function prizeText(p: any): string
	local parts = {}
	if (p.coins or 0) > 0 then
		table.insert(parts, `🪙 {Ui.commas(p.coins)}`)
	end
	if (p.bucks or 0) > 0 then
		table.insert(parts, `💎 {p.bucks}`)
	end
	if (p.crates or 0) > 0 then
		table.insert(parts, `📦 {p.crates} Gold Crate{if p.crates == 1 then "" else "s"}`)
	end
	return table.concat(parts, "   ")
end

-- The intro: dark screen, thunder, BOSS RACE, the boss's name and lines; then `go`. A tap skips.
function Boss.intro(parent: Instance, b: any, go: () -> ())
	local gui = parent:FindFirstAncestorWhichIsA("ScreenGui") or parent
	local col = Color3.fromHex(b.color)
	local done = false
	local root = Ui.new("TextButton", { Name = "BossIntro", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#07040a"), BackgroundTransparency = 1, ZIndex = 200, Parent = gui })
	local function finish()
		if done then
			return
		end
		done = true
		root:Destroy()
		go()
	end
	root.Activated:Connect(finish)
	local glow = Ui.new("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.2, 0.7), BackgroundColor3 = col, BackgroundTransparency = 1, ZIndex = 201, Parent = root })
	Ui.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1) }), Rotation = 90, Parent = glow })
	-- Hazard bars sweeping in from the sides.
	local bars = {}
	for i, yy in { 0.2, 0.8 } do
		local bar = Ui.new("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(if i == 1 then -0.6 else 1.6, yy), Size = UDim2.new(1.1, 0, 0, 10), BackgroundColor3 = RED, ZIndex = 202, Parent = root })
		bars[i] = bar
	end
	local warn = Ui.text({ Text = "⚠ BOSS RACE ⚠", TextSize = 64, TextColor3 = Color3.fromHex("#ffeb3b"), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.new(1, 0, 0, 80), Stroke = 4, Shadow = 4, Visible = false, ZIndex = 203, Parent = root })
	local scale = Ui.new("UIScale", { Scale = 2.4, Parent = warn })
	local car = Thumb.car(b.car, UDim2.fromOffset(300, 170), { color = b.color })
	car.AnchorPoint = Vector2.new(0.5, 0.5)
	car.Position = UDim2.fromScale(1.4, 0.52)
	car.ZIndex = 203
	local stand = CarStand.put(car, root, { aspect = 300 / 170, slot = true })
	local name = Ui.text({ Text = `{b.icon} {b.name}`, TextSize = 46, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.new(1, 0, 0, 54), Stroke = 4, Shadow = 4, Visible = false, ZIndex = 203, Parent = root })
	local sub = Ui.text({ Text = string.upper(b.title), Body = true, Weight = "heavy", TextSize = 20, TextColor3 = col:Lerp(Ui.WHITE, 0.35), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.75), Size = UDim2.new(1, 0, 0, 26), Visible = false, ZIndex = 203, Parent = root })
	local line = Ui.text({ Text = "", Body = true, Weight = "heavy", TextSize = 22, TextWrapped = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.82), Size = UDim2.new(0.9, 0, 0, 60), Stroke = 2, ZIndex = 203, Parent = root })
	-- The shadowed words' letters sit above their shadow.
	for _, l in { warn, name } do
		local f = l:FindFirstChild("Face") :: TextLabel?
		if f then
			f.ZIndex = l.ZIndex + 1
			f.Visible = true
		end
	end
	Ui.text({ Text = "Tap to skip", Body = true, TextSize = 13, TextColor3 = Ui.MUTED, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -10), Size = UDim2.fromOffset(120, 18), ZIndex = 203, Parent = root })

	local fast = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	task.spawn(function()
		TweenService:Create(root, fast, { BackgroundTransparency = 0.08 }):Play()
		-- Drums, a dark brass stab and a rumble (Sounds/Sfx boss), with a thunderclap.
		pcall(Sfx.boss)
		pcall(Sfx.thunder, 0.5)
		task.wait(0.25)
		if done then
			return
		end
		TweenService:Create(glow, TweenInfo.new(0.6), { BackgroundTransparency = 0.45 }):Play()
		TweenService:Create(bars[1], TweenInfo.new(0.35, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.2) }):Play()
		TweenService:Create(bars[2], TweenInfo.new(0.35, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.8) }):Play()
		warn.Visible = true
		TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		task.wait(0.6)
		if done then
			return
		end
		pcall(Sfx.horn)
		TweenService:Create(stand, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
		name.Visible = true
		sub.Visible = true
		for _, l in b.intro do
			if done then
				return
			end
			line.Text = `“{l}”`
			line.MaxVisibleGraphemes = 0
			for n = 1, #l + 2 do
				if done then
					return
				end
				line.MaxVisibleGraphemes = n
				task.wait(0.025)
			end
			task.wait(0.9)
		end
		task.wait(0.3)
		finish()
	end)
end

local function draw(page: Frame, _ctx: any, api: any, info: any)
	local me = Players.LocalPlayer and Players.LocalPlayer.UserId or 0
	local b = Bosses.byId(info.boss) or Bosses.forWeek(info.week)
	local col = Color3.fromHex(b.color)
	local v = venues.venue(b.venue)
	local car = data.carDef(b.car)
	local skill = car.skill and data.SKILLS[car.skill]

	-- Left: the boss's banner.
	local left = Ui.new("Frame", { Size = UDim2.new(0.4, -6, 1, 0), BackgroundTransparency = 1, Parent = page })
	local _, banner = api.tile(left, { Size = UDim2.fromScale(1, 1) }, col:Lerp(Color3.fromHex("#1a0610"), 0.45):ToHex(), "#07040a", true)
	banner.ClipsDescendants = true
	Ui.text({ Text = `{v.icon} {v.name}   {distance.DIST[b.dist].label}{if b.night then "   🌙" else ""}`, Body = true, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 12), Size = UDim2.new(1, -28, 0, 18), Parent = banner })
	local nameL = Ui.text({ Text = `{b.icon} {b.name}`, TextSize = 30, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 0, 38), Stroke = 3, Shadow = 3, Parent = banner })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 30, MinTextSize = 16, Parent = nameL })
	Ui.text({ Text = string.upper(b.title), Body = true, Weight = "heavy", TextSize = 14, TextColor3 = col:Lerp(Ui.WHITE, 0.4), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 74), Size = UDim2.new(1, -28, 0, 18), Parent = banner })
	-- (As tall as the banner has room for between the title and the words.)
	local pageW, pageH = api.measure(page)
	local picH = math.clamp(pageH - 230, 140, 250)
	local pic = Thumb.car(car.id, UDim2.new(1, -20, 0, picH), { color = b.color })
	pic.Position = UDim2.fromOffset(10, 100)
	-- (Small enough that its painted slot stays inside the banner and clear of the boss's words.)
	CarStand.put(pic, banner, { aspect = (pageW * 0.4 - 26) / picH, fill = 0.7, slot = true })
	Ui.text({ Text = `“{if info.slain then b.beaten else table.concat(b.intro, " ")}”`, Body = true, Weight = "heavy", TextSize = 15, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(14, 110 + picH), Size = UDim2.new(1, -28, 0, 64), Parent = banner })
	local chipT = `{car.name}{if skill then `  {skill.icon} {skill.name}` else ""}`
	local c = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -12), Size = UDim2.new(1, -24, 0, 26), BackgroundColor3 = Ui.BLACK, BackgroundTransparency = 0.45, Parent = banner }, { Ui.corner(12) })
	Ui.text({ Text = chipT, Body = true, Weight = "heavy", TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -12, 1, 0), Position = UDim2.fromOffset(6, 0), Parent = c })

	local right = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.6, -6, 1, 0), BackgroundTransparency = 1, Parent = page })
	-- The series: three slots, won/lost/next, and the race button.
	local vs = Ui.new("Frame", { Name = "Series", Size = UDim2.new(1, 0, 0, 74), BackgroundColor3 = Ui.WHITE, Parent = right }, {
		Ui.corner(14),
		Ui.stroke(2.5, col),
	})
	Ui.text({ Text = `BEST OF {Bosses.BEST_OF}`, TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 6), Size = UDim2.fromOffset(160, 16), Parent = vs })
	local pips = Ui.new("Frame", { Position = UDim2.fromOffset(12, 26), Size = UDim2.fromOffset(Bosses.BEST_OF * 44, 38), BackgroundTransparency = 1, Parent = vs }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i = 1, Bosses.BEST_OF do
		local state = if i <= info.wins then "won" elseif i <= info.wins + info.losses then "lost" else "open"
		local f = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(38, 38), BackgroundColor3 = if state == "won" then Color3.fromHex("#66bb6a") elseif state == "lost" then RED else Color3.fromHex("#f4f6fa"), Parent = pips }, { Ui.round(), Ui.stroke(2, Ui.LINE) })
		Ui.text({ Text = if state == "won" then "✔" elseif state == "lost" then "✖" else tostring(i), TextSize = 18, TextColor3 = if state == "open" then Ui.INK else Ui.WHITE, Size = UDim2.fromScale(1, 1), Parent = f })
	end
	-- Losses sort after wins in the pips, so a 1-1 series shows ✔ ✖ 3.
	local label = if info.wins + info.losses == 0 then `👹 Race  ⛽{data.RACE_FUEL}` else `▶ Race {info.wins + info.losses + 1}  ⛽{data.RACE_FUEL}`
	Ui.buy({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(170, 50), Parent = vs }, label, "red", function()
		-- The intro opens each new series (not in the emulator, where it would sit over every
		-- button the audit presses).
		if info.wins + info.losses == 0 and RunService:IsRunning() then
			Boss.intro(page, b, function()
				api.start("boss", nil)
			end)
		else
			api.start("boss", nil)
		end
	end)

	-- The prize.
	local got = info.slain
	local reward = Ui.new("Frame", { Name = "Reward", Position = UDim2.fromOffset(0, 82), Size = UDim2.new(1, 0, 0, 96), BackgroundColor3 = if got then Color3.fromHex("#e8f5e9") else Color3.fromHex("#fff8e1"), Parent = right }, {
		Ui.corner(14),
		Ui.stroke(2.5, if got then GREEN else Color3.fromHex("#ffb300")),
	})
	Ui.text({ Text = if got then `✔ Beaten this week   👹 {Bosses.TITLE}` else `👑 Beat {b.name} to win`, TextSize = 18, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 24), Parent = reward })
	if got then
		Ui.text({ Text = `New boss in {trial.shortLeft(info.leftMs)}   race again for a faster time`, Body = true, Weight = "heavy", TextSize = 14, TextWrapped = true, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 36), Size = UDim2.new(1, -24, 0, 36), Parent = reward })
	else
		-- Each thing it pays, by its own picture: the coins, the gems, the real Gold Crate, the title.
		local row = Ui.new("Frame", { Name = "Prizes", Position = UDim2.fromOffset(12, 38), Size = UDim2.new(1, -24, 0, 50), BackgroundTransparency = 1, Parent = reward }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 18), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local function prize(order: number, kind: string, icon: string, words: string)
			local w = math.ceil(Ui.textWidth(words, 17)) + 4
			local f = Ui.new("Frame", { Name = kind, LayoutOrder = order, Size = UDim2.fromOffset(48 + w, 50), BackgroundTransparency = 1, Parent = row })
			RewardPic.draw(kind, icon, f, if string.find(kind, "crate", 1, true) then 48 else 38, UDim2.fromOffset(21, 25), 2)
			Ui.text({ Text = words, TextSize = 17, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(0, w, 1, 0), Parent = f })
		end
		local p = info.prize
		if (p.coins or 0) > 0 then
			prize(1, "coin", "💰", Ui.commas(p.coins))
		end
		if (p.bucks or 0) > 0 then
			prize(2, "bucks", "💎", tostring(p.bucks))
		end
		if (p.crates or 0) > 0 then
			prize(3, `crate:{CRATE}`, "📦", `×{p.crates}`)
		end
		prize(4, "title", "👹", Bosses.TITLE)
	end

	-- The board: the week's fastest boss beats.
	local boardF = Ui.new("Frame", { Name = "Board", Position = UDim2.fromOffset(0, 186), Size = UDim2.new(1, 0, 1, -186), BackgroundColor3 = Ui.WHITE, Parent = right }, {
		Ui.corner(14),
		Ui.stroke(2, Ui.LINE),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 8) }),
		Ui.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Ui.text({ Text = "⚡ Fastest boss beats this week", LayoutOrder = 0, TextSize = 16, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 22), Parent = boardF })
	local bd = info.board
	if not bd or #bd.top == 0 then
		-- (In the middle of the empty board.)
		Ui.text({ Name = "Empty", Text = "Nobody has beaten the boss yet.\nBe the first!", LayoutOrder = 1, Body = true, Weight = "heavy", TextSize = 16, TextWrapped = true, TextColor3 = Ui.MUTED, Size = UDim2.new(1, 0, 1, -40), Parent = boardF })
	else
		for i, r in bd.top do
			local mine = r.owner == me
			local row = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = Color3.fromHex("#fff8e1"), BackgroundTransparency = if mine then 0 else 1, Parent = boardF }, { Ui.corner(6) })
			Ui.text({ Text = `{MEDAL[r.place] or `#{r.place}`}  {r.town or "A town"}`, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -90, 1, 0), Parent = row })
			Ui.text({ Text = string.format("%.3fs", r.t), TextSize = 14, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 0), Size = UDim2.fromOffset(84, 24), Parent = row })
		end
		if bd.me and bd.me.place > #bd.top then
			Ui.text({ Text = `You: #{bd.me.place}   {string.format("%.3fs", bd.me.t)}`, LayoutOrder = 99, Body = true, Weight = "heavy", TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 20), Parent = boardF })
		end
	end
end

function Boss.draw(page: Frame, ctx: any, api: any)
	Ui.text({ Text = "The boss is warming up...", Body = true, TextSize = 20, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.MUTED, Parent = page })
	task.spawn(function()
		local ok, info = Remote.race("list", { mode = "boss" }, true)
		if not page.Parent then
			return
		end
		page:ClearAllChildren()
		if not ok or not info then
			Ui.text({ Text = "📡 Couldn't reach the boss", Body = true, TextSize = 20, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.MUTED, Parent = page })
			return
		end
		Boss.last = info
		draw(page, ctx, api, info)
	end)
end

-- The race screen: the boss in the title, the series after each race, their words, and the next
-- race of the series (or a new series) on the result card.
function Boss.extras(_ctx: any, _which: any, started: any, again: (string, any) -> () -> ()): DragStrip.Extras
	local e = started.extra or {}
	local b = Bosses.byId(e.boss or "") or Bosses.LIST[1]
	return {
		title = `👹 {b.name}   Race {(e.race or 0) + 1} of {Bosses.BEST_OF}`,
		icon = "👹",
		heading = function(res: any): string?
			local bs = res.boss
			if not bs then
				return nil
			end
			if bs.state == "won" then
				return "BOSS DEFEATED!"
			elseif bs.state == "lost" then
				return "THE BOSS WINS"
			end
			return `{bs.wins} - {bs.losses}`
		end,
		quote = function(res: any): string?
			local bs = res.boss
			if bs and bs.state == "won" then
				return b.beaten
			end
			return if res.won then nil else b.taunt
		end,
		view = function(card: Frame, res: any, y: number): number
			local bs = res.boss
			if not bs then
				return y
			end
			-- The week's first series won: the title's fanfare under the result's own sound.
			if bs.state == "won" and bs.prize then
				task.delay(0.8, function()
					pcall(Sfx.title)
				end)
			end
			if bs.prize and prizeText(bs.prize) ~= "" then
				Ui.text({ Text = `🎁 {prizeText(bs.prize)}`, TextSize = 18, TextColor3 = Color3.fromHex("#e65100"), Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 24), Parent = card })
				y += 28
			end
			if bs.prize then
				Ui.text({ Text = `👹 You're a {Bosses.TITLE} this week!`, Body = true, Weight = "heavy", TextSize = 15, TextColor3 = Ui.INK, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 20), Parent = card })
				y += 26
			end
			if bs.place then
				Ui.text({ Text = `⚡ {MEDAL[bs.place] or `#{bs.place}`} fastest boss beat this week   {string.format("%.3fs", bs.best)}`, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.MUTED, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 20), Parent = card })
				y += 24
			end
			return y
		end,
		buttons = function(res: any): { DragStrip.Button }?
			local bs = res.boss
			local over = bs and bs.state ~= "on"
			local label = if over then `↻ New series   ⛽{data.RACE_FUEL}` else `▶ Race {(bs and (bs.wins + bs.losses) or 0) + 1}   ⛽{data.RACE_FUEL}`
			return { { text = "Back", kind = "garage" }, { text = label, go = again("boss", nil) } }
		end,
	}
end

return Boss
