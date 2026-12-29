--!strict
-- Coast to Coast's page in the Race menu (shared/CoastRace; client/CoastRace runs the race): the race
-- and this week's weather over its six stages, the medal times for the car you're racing with, one
-- RACE button (from anywhere in the game), what there is to win, drawn as itself, and the week's best
-- times with what the top three get.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local C = require(Shared:WaitForChild("CoastRace")) :: any
local data = require(Game.data) :: any
local trial = require(Game.trial) :: any
local raceCar = require(Game.raceCar) :: any
local Ui = require(script.Parent.Parent.Ui) :: any
local Thumb = require(script.Parent.Parent.Thumb) :: any
local CarStand = require(script.Parent.Parent.CarStand) :: any
local RewardPic = require(script.Parent.Parent.RewardPic) :: any

local Coast = {}
Coast.id = "coast"
Coast.title = "Coast to Coast"

local PLACE = { "🥇", "🥈", "🥉" }
local MEDALS = { "gold", "silver", "bronze" }
local CAP = 60 * 60 * 1000 -- (server/CoastRace's: a board score is this less the milliseconds)

local function list(name: string): { number }
	local out = {}
	local v = Players.LocalPlayer and Players.LocalPlayer:GetAttribute(name)
	for n in string.gmatch(if type(v) == "string" then v else "", "[^,]+") do
		table.insert(out, tonumber(n) or 0)
	end
	return out
end

local function boardValue(): StringValue?
	local remotes = ReplicatedStorage:FindFirstChild("Cartopia")
	return remotes and remotes:FindFirstChild("CoastBoard") :: StringValue?
end

-- The week, its forecast, my medal and best in it, and how many of the four are Gold.
function Coast.facts(): any
	local now = workspace:GetServerTimeNow()
	local week = C.week(now)
	local f, i = C.forecastOf(week)
	local medals, bests = list("CoastMedals"), list("CoastBests")
	local golds = 0
	for k = 1, #C.FORECASTS do
		if (medals[k] or 0) >= 3 then
			golds += 1
		end
	end
	return { week = week, f = f, i = i, medals = medals, medal = medals[i] or 0, best = bests[i] or 0, golds = golds, left = trial.shortLeft((C.weekEnds(now) - now) * 1000) }
end

function Coast.short(ms: number): string
	return C.short(ms / 1000)
end

local function panel(parent: Instance, props: { [string]: any }): Frame
	props.BackgroundColor3 = Ui.WHITE
	props.Parent = parent
	return Ui.new("Frame", props, { Ui.corner(16), Ui.stroke(2, Ui.EDGE) })
end

function Coast.draw(page: Frame, ctx: any, api: any)
	local IslandRace = require(script.Parent.Parent.Popups.IslandRace) :: any
	local W, H = api.measure(page)
	local small = H < 520
	local G = if small then 8 else 12
	local q = Coast.facts()
	local car = api.myCar()
	local pi = if car then raceCar.carPi(car) else 40
	local lw = math.floor(W * 0.54)
	local rw = W - lw - 12

	-- ---- Left: the race ----
	local BTN = if small then 50 else 62
	local TIMES = if small then 52 else 74
	local SKY = if small then 84 else 118
	local bannerH = H - BTN - TIMES - SKY - 3 * G - 6
	local at = 0
	api.banner(page, "Banner", lw, bannerH, {
		place = "coast",
		colors = { "#3aa0ff", "#ff5a2a" },
		title = "Coast to Coast",
		rows = if small then { { `{C.miles(C.finish())} miles`, "🪙 1,000 a stage" } } else { { `{C.miles(C.finish())} miles`, `Up to {C.FIELD} drivers`, "🪙 1,000 a stage" } },
	})
	at = bannerH + G
	-- This week's weather, a cell for each stage over the stage's colour.
	local sky = panel(page, { Name = "Forecast", Position = UDim2.fromOffset(1, at), Size = UDim2.fromOffset(lw - 2, SKY) })
	local head = if small then 26 else 34
	Ui.text({ Name = "Name", Text = q.f.name, TextSize = if small then 19 else 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, if small then 4 else 8), Size = UDim2.new(0.65, 0, 0, head - 4), Parent = sky })
	Ui.text({ Name = "Left", Text = `⏳ {q.left}`, TextSize = if small then 16 else 19, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, if small then 4 else 8), Size = UDim2.new(0.33, 0, 0, head - 4), Parent = sky })
	local cellGap = 6
	local cw = (lw - 2 - 24 - cellGap * 5) / 6
	local ch = SKY - head - 10
	for i, st in C.stages() do
		local cell = Ui.new("Frame", { Name = `Stage{i}`, Position = UDim2.fromOffset(12 + (i - 1) * (cw + cellGap), head), Size = UDim2.fromOffset(cw, ch), BackgroundColor3 = Color3.fromHex(st.color), Parent = sky }, { Ui.corner(10) })
		local size = math.floor(ch * 0.72)
		Ui.emojiIcon({ Text = q.f.skies[i].icon, TextSize = size, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size + 6, size + 6), Parent = cell })
	end
	at += SKY + G
	-- The three times for this car, the ones already won ticked.
	local times = panel(page, { Name = "Medals", Position = UDim2.fromOffset(1, at), Size = UDim2.fromOffset(lw - 2, TIMES) })
	local t: any = C.times(pi)
	for i, m in MEDALS do
		local cell = Ui.new("Frame", { Name = m, Position = UDim2.fromScale((i - 1) / 3, 0), Size = UDim2.fromScale(1 / 3, 1), BackgroundTransparency = 1, Parent = times })
		local d = if small then 32 else 42
		local words = C.short(t[m])
		local ts = if small then 20 else 25
		local tw = Ui.textWidth(words, ts)
		local x = math.floor(((lw - 2) / 3 - d - 8 - tw) / 2)
		local won = q.medal >= C.RANK[m]
		-- (Always in its own colour, so each time says what it's for.)
		local badge = IslandRace.medal(cell, m, d, UDim2.new(0, x, 0.5, -d * 0.66), Vector2.new(0, 0))
		if won then
			Ui.emojiIcon({ Name = "Won", Text = "✅", TextSize = math.floor(d * 0.46), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -2, 1, -4), Size = UDim2.fromOffset(math.floor(d * 0.46) + 4, math.floor(d * 0.46) + 4), ZIndex = 6, Parent = badge })
		end
		Ui.text({ Name = "Time", Text = words, TextSize = ts, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x + d + 8, 0), Size = UDim2.new(0, tw + 6, 1, 0), Parent = cell })
	end
	at += TIMES + G
	Ui.buy({ Name = "Race", Position = UDim2.fromOffset(1, at), Size = UDim2.fromOffset(lw - 2, BTN), Parent = page }, if car then "RACE" else "Get a car first", if car then "green" else "grey", if car then function()
		(require(script.Parent.Parent.CoastRace) :: any).join()
	end else nil, if small then 24 else 30)

	-- ---- Right: what there is to win, then the week's best ----
	local side = Ui.scroller({ Name = "Side", Position = UDim2.fromOffset(lw + 12, 0), Size = UDim2.fromOffset(rw, H), Parent = page })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = side })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 8), Parent = side })
	local iw = rw - 11
	local function prizeCard(order: number, name: string, h: number, colors: { string }): Frame
		local f = Ui.new("Frame", { Name = name, LayoutOrder = order, Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = Ui.WHITE, Parent = side }, { Ui.corner(16), Ui.stroke(2.5, Ui.LINE), Ui.gradient(colors[1], colors[2]) })
		return f
	end
	local function amount(parent: Instance, pic: string, icon: string, words: string, x: number, y: number)
		RewardPic.draw(pic, icon, parent, 24, UDim2.fromOffset(x + 13, y + 13), 3)
		Ui.text({ Name = "Amount", Text = words, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x + 32, y), Size = UDim2.fromOffset(Ui.textWidth(words, 20) + 8, 26), Stroke = 2.5, Parent = parent })
	end
	-- The first Gold: the Sunchaser, its coins and its title.
	local P = C.FIRST_GOLD
	local anyGold = q.golds > 0
	local first = prizeCard(1, "FirstGold", 142, { "#ffb64a", "#e8542a" })
	Ui.text({ Name = "Head", Text = "FIRST GOLD", TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -60, 0, 24), Stroke = 2.5, Parent = first })
	local def = data.carDef(P.car)
	if def then
		local pic = Thumb.new("Cars", P.car, UDim2.fromScale(1, 1), Color3.fromHex(def.colors and def.colors[1] or "#ff7a2a"))
		local well = Ui.new("Frame", { Name = "Car", Position = UDim2.fromOffset(10, 34), Size = UDim2.fromOffset(iw * 0.46, 72), BackgroundTransparency = 1, Parent = first })
		CarStand.put(pic, well, { aspect = 1.8 })
	end
	Ui.text({ Name = "CarName", Text = P.carName, TextSize = 22, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -8), Size = UDim2.fromOffset(iw * 0.46, 28), Stroke = 2.5, Parent = first })
	amount(first, "coin", "🪙", Ui.commas(P.coins), iw * 0.5, 42)
	Ui.text({ Name = "Title", Text = `👑 {P.title}`, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(iw * 0.5 + 2, 76), Size = UDim2.new(0.5, -8, 0, 26), Stroke = 2.5, Parent = first })
	if anyGold then
		Ui.text({ Name = "Won", Text = "✔", TextSize = 26, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 6), Size = UDim2.fromOffset(30, 30), Stroke = 2.5, Parent = first })
	end
	-- Gold in all four: the paint, the coins, the gems, and how it's going.
	local A = C.ALL_GOLD
	local all = prizeCard(2, "AllGold", 150, { "#ff6fa8", "#7a3fd6" })
	Ui.text({ Name = "Head", Text = "GOLD IN ALL 4 FORECASTS", TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -20, 0, 24), Stroke = 2.5, Parent = all })
	RewardPic.draw("skin:" .. A.paint, "🎨", all, 54, UDim2.fromOffset(iw * 0.23 + 4, 64), 3)
	Ui.text({ Name = "PaintName", Text = A.paintName, TextSize = 20, Position = UDim2.fromOffset(10, 92), Size = UDim2.fromOffset(iw * 0.46 - 6, 24), Stroke = 2.5, Parent = all })
	amount(all, "coin", "🪙", Ui.commas(A.coins), iw * 0.5, 40)
	amount(all, "bucks", "💎", Ui.commas(A.gems), iw * 0.5, 72)
	local fw = (iw - 28 - 3 * 6) / 4
	for k, f in C.FORECASTS do
		local got = (q.medals[k] or 0) >= 3
		local b = Ui.new("Frame", { Name = f.id, Position = UDim2.fromOffset(14 + (k - 1) * (fw + 6), 118), Size = UDim2.fromOffset(fw, 24), BackgroundColor3 = if got then Color3.fromHex("#ffd23f") else Color3.fromHex("#2a1a55"), BackgroundTransparency = if got then 0 else 0.35, Parent = all }, { Ui.round() })
		Ui.emojiIcon({ Text = f.icon, TextSize = 17, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(22, 22), Parent = b })
	end

	-- The week's best.
	local holder = Ui.new("Frame", { Name = "Board", LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 10), BackgroundTransparency = 1, Parent = side })
	local function board()
		holder:ClearAllChildren()
		local v = boardValue()
		local ok, rows = pcall(function()
			return HttpService:JSONDecode((v :: StringValue).Value)
		end)
		rows = if ok and type(rows) == "table" then rows else {}
		Ui.text({ Name = "Head", Text = "BEST THIS WEEK", TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(6, 2), Size = UDim2.new(1, -12, 0, 26), Parent = holder })
		local y = 32
		for i = 1, math.max(3, #rows) do
			local r = rows[i]
			local mine = r ~= nil and Players.LocalPlayer ~= nil and r.name == Players.LocalPlayer.Name
			local prize = C.WEEKLY[i]
			local h = if prize then 58 else 38
			local row = Ui.new("Frame", { Name = `Row{i}`, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = if mine then Ui.PICK else Ui.WHITE, Parent = holder }, { Ui.corner(12), Ui.stroke(2, if mine then Color3.fromHex("#2f8df0") else Ui.EDGE) })
			Ui.text({ Name = "Place", Text = PLACE[i] or tostring(i), TextSize = if prize then 26 else 18, TextColor3 = Ui.INK, Position = UDim2.fromOffset(4, 0), Size = UDim2.new(0, 38, 1, 0), Parent = row })
			Ui.text({ Name = "Name", Text = if r then r.name else "No time yet", Body = true, Weight = "heavy", TextSize = 17, TextColor3 = if r then Ui.INK else Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(46, if prize then 6 else 0), Size = UDim2.new(1, -128, 0, if prize then 22 else h), Parent = row })
			if r then
				Ui.text({ Name = "Time", Text = C.short((CAP - r.score) / 1000), TextSize = 19, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, if prize then 5 else 0), Size = UDim2.fromOffset(72, if prize then 24 else h), Parent = row })
			end
			if prize then
				Ui.text({ Name = "Prize", Text = `🪙 {Ui.commas(prize.coins)}   💎 {prize.gems}   👑`, Body = true, Weight = "heavy", TextSize = 15, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(46, 30), Size = UDim2.new(1, -56, 0, 20), Parent = row })
			end
			y += h + 6
		end
		Ui.text({ Name = "Crown", Text = `👑 {C.WEEKLY_TITLE}`, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.INK, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 22), Parent = holder })
		holder.Size = UDim2.new(1, 0, 0, y + 26)
	end
	board()
	local v = boardValue()
	if v then
		local conn = v:GetPropertyChangedSignal("Value"):Connect(board)
		page.Destroying:Connect(function()
			conn:Disconnect()
		end)
	end
	local _ = ctx
end

return Coast
