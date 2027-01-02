--!strict
-- A building's own sheet, as the web game's UpgradePanel (ui/Upgrade.tsx): its next level's look,
-- the level pips, a Now / Level n+1 table, the green Upgrade button, its colour themes and, for
-- businesses that take one, who drives for it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local merge = require(Game.merge) :: any
local cityLook = require(Game.cityLook) :: any
local NeonTown = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("NeonTown")) :: any
local Remote = require(script.Parent.Remote)
local Ui = require(script.Parent.Ui)
local Thumb = require(script.Parent.Thumb)
local Rave = require(script.Parent.Rave)
local StreetCard = require(script.Parent.StreetCard)
local Themed = require(ReplicatedStorage.Shared:WaitForChild("ThemedStreets")) :: any

local Upgrade = {}

local W = 520
local GAP = 14

local function time(sec: number): string
	if sec >= 60 then
		local s = sec % 60
		return `{sec // 60}m` .. (if s > 0 then ` {s}s` else "")
	end
	return `{sec}s`
end

local function carDefOf(c: any): any
	return data.carDef(c.model)
end

-- The level pips: gold up to the building's level, grey after.
local function pips(parent: Instance, order: number, level: number, max: number)
	local row = Ui.new("Frame", { Name = "Pips", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 12), BackgroundTransparency = 1, Parent = parent }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 5) }),
	})
	for i = 1, max do
		local p = Ui.new("Frame", { Size = UDim2.fromOffset(26, 12), BackgroundColor3 = if i <= level then Ui.WHITE else Color3.fromHex("#cfd8dc"), BorderSizePixel = 0, LayoutOrder = i, Parent = row }, { Ui.corner(6) })
		if i <= level then
			Ui.gradient("#ffd54f", "#ff8f00").Parent = p
		end
	end
end

-- The Driver box: the car on the job, or the player's cars to pick from (favourites first).
local function driverBox(parent: Instance, order: number, s: any, b: any, d: any, picking: boolean, repick: (boolean) -> ()): number
	local lvl = data.buildingLevel(b)
	local car: any = nil
	for _, c in s.cars do
		if c.uid == b.car then
			car = c
		end
	end
	local box = Ui.new("Frame", { Name = "Driver", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 100), BackgroundColor3 = Ui.WHITE, Parent = parent }, {
		Ui.corner(12),
		Ui.stroke(2, Color3.fromHex("#f8bbd0")),
	})
	local pink = Color3.fromHex("#ad1457")
	if car and not picking then
		local cd = carDefOf(car)
		local broken = car.flat or car.lowFuel
		local pic = Ui.new("Frame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(84, 64), BackgroundColor3 = Color3.fromHex("#eef3fa"), Parent = box }, { Ui.corner(10) })
		Thumb.new("Cars", cd.id, UDim2.fromScale(1, 1), Color3.fromHex(car.color or "#ffffff")).Parent = pic
		Ui.text({ Text = `🚗 {cd.name}`, TextSize = 21, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(108, 14), Size = UDim2.new(1, -250, 0, 26), Parent = box })
		local bonus = if broken
			then "🛞 Fix it first"
			else `{if data.loves(cd, d.id) then "❤️ +25%" else "+10%"}    🪙 {Ui.commas(data.driverPayout(d, lvl, store.workingDriver(s, b), Themed.bonus(s, b.uid)))}`
		Ui.text({ Text = bonus, Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Color3.fromHex(if broken then "#e65100" else "#2e7d32"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(108, 46), Size = UDim2.new(1, -250, 0, 24), Parent = box })
		Ui.buy({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(120, 50), Parent = box }, "Change", "garage", function()
			repick(true)
		end, 20)
		box.Size = UDim2.new(1, 0, 0, 88)
		return 88
	end
	Ui.text({ Text = if car then "🚗 New driver" else "🚗 Pick a driver", TextSize = 22, TextColor3 = pink, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -90, 0, 28), Parent = box })
	if picking then
		local cancel = Ui.new("TextButton", { Name = "Cancel", Text = "✕", FontFace = Ui.HEAVY, TextSize = 22, TextColor3 = Color3.fromHex("#607d8b"), BackgroundColor3 = Color3.fromHex("#eceff1"), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8), Size = UDim2.fromOffset(40, 40), Parent = box }, { Ui.corner(10) })
		cancel.Activated:Connect(function()
			repick(false)
		end)
	end
	local cars = table.clone(s.cars)
	table.sort(cars, function(x, y)
		local fx = if data.loves(carDefOf(x), d.id) then 1 else 0
		local fy = if data.loves(carDefOf(y), d.id) then 1 else 0
		return fx > fy
	end)
	-- (No line of small print under the title: each car's row shows its +10% / ❤️ +25%.)
	local y = 48
	for _, c in cars do
		local cd = carDefOf(c)
		local fan = data.loves(cd, d.id)
		local at: any = nil
		for _, o in s.buildings do
			if o.car == c.uid and o.uid ~= b.uid then
				at = o
			end
		end
		local pick = Ui.new("TextButton", {
			Text = "",
			AutoButtonColor = false,
			Position = UDim2.fromOffset(10, y),
			Size = UDim2.new(1, -20, 0, 68),
			BackgroundColor3 = Color3.fromHex(if fan then "#fff5f8" else "#fafafa"),
			Parent = box,
		}, { Ui.corner(10), Ui.stroke(2, Color3.fromHex(if c.uid == b.car then "#66bb6a" elseif fan then "#f48fb1" else "#e0e0e0")) })
		local pic = Ui.new("Frame", { Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(72, 56), BackgroundTransparency = 1, Parent = pick })
		Thumb.new("Cars", cd.id, UDim2.fromScale(1, 1), Color3.fromHex(c.color or "#ffffff")).Parent = pic
		local notes = {}
		if at then
			table.insert(notes, `at {data.buildingDef(at.def).name}`)
		end
		if c.flat then
			table.insert(notes, "🛞 flat tire")
		end
		if c.lowFuel then
			table.insert(notes, "⛽ out of gas")
		end
		Ui.text({ Text = cd.name, TextSize = 19, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(90, if #notes > 0 then 10 else 0), Size = UDim2.new(1, -200, if #notes > 0 then 0 else 1, if #notes > 0 then 24 else 0), Parent = pick })
		if #notes > 0 then
			Ui.text({ Text = table.concat(notes, "   "), Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Color3.fromHex("#37506a"), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(90, 36), Size = UDim2.new(1, -200, 0, 20), Parent = pick })
		end
		Ui.text({ Text = if fan then "❤️ +25%" else "+10%", TextSize = 20, TextColor3 = Color3.fromHex(if fan then "#ad1457" else "#37506a"), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0, 100, 1, 0), Parent = pick })
		pick.Activated:Connect(function()
			Remote.act("assignCar", b.uid, c.uid)
			repick(false)
		end)
		y += 76
	end
	if car then
		Ui.buy({ Name = "Off", Position = UDim2.fromOffset(10, y + 2), Size = UDim2.new(1, -20, 0, 48), Parent = box }, "🚫 No driver", "grey", function()
			Remote.act("assignCar", b.uid, nil)
			repick(false)
		end, 20)
		y += 58
	end
	if #cars == 0 then
		Ui.text({ Text = "🚗 No cars yet", TextSize = 22, TextColor3 = Ui.INK, Position = UDim2.fromOffset(10, y), Size = UDim2.new(1, -20, 0, 40), Parent = box })
		y += 44
	end
	box.Size = UDim2.new(1, 0, 0, y + 4)
	return y + 4
end

function Upgrade.open(ctx: any, uid: string?): Instance?
	local s0 = store.useGame.getState()
	local b0: any = nil
	for _, o in s0.buildings do
		if o.uid == uid then
			b0 = o
		end
	end
	if not b0 or not data.themable(data.buildingDef(b0.def)) then
		ctx.toast("That building has nothing to upgrade")
		return nil
	end
	local d = data.buildingDef(b0.def)
	local overlay, sheet, body = Ui.panel(ctx.gui, d.name, { width = W, onClose = ctx.close })
	local title = (sheet :: any).Head.Title :: TextLabel
	local limit = (sheet.Parent :: Instance):FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint
	local list = Ui.scroller({ Name = "List", Position = UDim2.fromOffset(-6, 0), Size = UDim2.new(1, 12, 1, 0), Parent = body })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 4), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = list })
	local picking = false

	local show: () -> ()
	local function draw()
		for _, c in list:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local s = store.useGame.getState()
		local b: any = nil
		for _, o in s.buildings do
			if o.uid == uid then
				b = o
			end
		end
		if not b then
			ctx.close()
			return
		end
		local canUp = data.upgradable(d)
		local lvl = data.buildingLevel(b)
		local maxL = data.maxLevel(d)
		local max = lvl >= maxL
		local nextL = if max then lvl else lvl + 1
		-- A merged block shows and upgrades all its buildings at once.
		local block = merge.groupOf(s.buildings, b.uid)
		local members = if block then block.members else { b }
		local k = #members
		local boost = if k > 1 then data.mergeBonus(k) else 0
		-- (What its shops earn on top: the block's, and its Themed Street's, as the store pays them.)
		local more = boost + Themed.bonus(s, b.uid)
		local one = data.buildingUpgradeCost(d, lvl)
		local cost = { coins = one.coins * k, parts = one.parts * k }
		local function sum(f: (any) -> number): number
			local t = 0
			for _, o in members do
				t += f(o)
			end
			return t
		end
		local rows: { { string } } = {}
		if d.jobSeconds then
			local driver = false
			for _, o in members do
				if store.workingDriver(s, o) then
					driver = true
				end
			end
			table.insert(rows, {
				if driver then "🪙 Per job 🚗" else "🪙 Per job",
				`{Ui.commas(sum(function(o) return data.driverPayout(d, lvl, store.workingDriver(s, o), more) end))}`,
				`{Ui.commas(sum(function(o) return data.driverPayout(d, nextL, store.workingDriver(s, o), more) end))}`,
			})
			if d.partsPayout then
				table.insert(rows, { "⚙️ Per job", `{data.mergedParts(d, lvl, more) * k}`, `{data.mergedParts(d, nextL, more) * k}` })
			end
			table.insert(rows, { "⏱ Job time", time(data.upgradeJobSeconds(d, lvl)), time(data.upgradeJobSeconds(d, nextL)) })
			table.insert(rows, { "⭐ XP per job", tostring(data.xpGain(s.level, data.jobXp(d, lvl, s.level) * k)), tostring(data.xpGain(s.level, data.jobXp(d, nextL, s.level) * k)) })
		end
		if data.decorGrows(d) then
			local function tour(l: number): number
				return math.floor(((l - 1) * data.TOURIST_PER_LEVEL * 100) / data.VISITORS.tourist.weight + 0.5)
			end
			table.insert(rows, { "📸 Tourists", `+{tour(lvl) * k}%`, `+{tour(nextL) * k}%` })
		end
		local function fuel(l: number): number
			return data.upgradeFuelCap(d, l) * k + (if k > 1 then data.mergedFuelExtra(d, l, k) else 0)
		end
		if data.upgradeFuelCap(d, nextL) > 0 then
			table.insert(rows, { "⛽ Max fuel", `+{fuel(lvl)}`, `+{fuel(nextL)}` })
		end
		if d.kind ~= "house" and data.levelName(d, nextL) ~= data.levelName(d, lvl) then
			table.insert(rows, { "🏠", data.levelName(d, lvl), data.levelName(d, nextL) })
		end
		local landmark = if block and merge.isLandmark(block) then merge.landmarkName(block) else nil
		-- A merged block of houses reaching level 10 becomes a landmark (a Vanguard or Globe Tower).
		local becomes = nil
		if block then
			local anchor = table.clone(block.anchor)
			anchor.level = nextL
			if merge.isLandmark({ anchor = anchor, cols = block.cols, rows = block.rows }) then
				becomes = merge.landmarkName(block)
			end
		end
		if d.kind == "house" then
			-- Only when the house actually turns into something else.
			local now = landmark or data.levelName(d, lvl)
			local after = becomes or data.levelName(d, nextL)
			if now ~= after then
				table.insert(rows, { "🏠", now, after })
			end
			table.insert(rows, { "👥 Residents", tostring(data.houseResidents(lvl) * k), tostring(data.houseResidents(nextL) * k) })
			table.insert(rows, { "⭐ Upgrade XP", "", `+{data.xpGain(s.level, data.buildingUpgradeXp(lvl) * k)}` })
		end
		-- Only what the next level changes ("Job time 30s ➜ 30s" read as if it had).
		for i = #rows, 1, -1 do
			if rows[i][2] == rows[i][3] then
				table.remove(rows, i)
			end
		end
		local name = landmark or (data.levelName(d, lvl) .. (if k > 1 then ` ×{k}` else ""))
		local heading = if canUp then `{name}  Lvl {lvl}` else name
		Ui.setText(title, heading)
		-- A landmark's or a block's name runs long: smaller letters, so it clears the close button.
		local n = utf8.len(heading) or #heading
		local size = if n > 22 then 22 elseif n > 14 then 25 else 32
		title.TextSize = size
		local face = title:FindFirstChild("Face")
		if face and face:IsA("TextLabel") then
			face.TextSize = size
		end

		local h = 0
		local order = 0
		local function add(height: number)
			order += 1
			h += height + GAP
		end
		-- The next level's look, with its tag.
		add(190)
		local preview = Ui.new("Frame", { Name = "Preview", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 190), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, Parent = list }, {
			Ui.corner(12),
			Ui.gradient("#e3f2fd", "#ffffff"),
		})
		Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.72, 0), Size = UDim2.fromOffset(176, 96), BackgroundColor3 = Color3.fromHex("#cfd8dc"), Parent = preview }, { Ui.round() })
		-- In the colours it wears in town; the landmark the block is or becomes in place of one house.
		local theme = NeonTown.own(cityLook.themeFor(b.tint, s.cityTheme, d.kind == "decor"), b.uid)
		local tower = if becomes == merge.GLOBE_NAME then "landmark:globe" elseif becomes then "landmark:vanguard" else nil
		if tower and not Thumb.has("Buildings", tower) then
			tower = nil
		end
		-- The look it has at that level (a Sky Tower, not the level 1 house; web LevelPreview).
		local shown = if canUp then nextL else lvl
		Thumb.new("Buildings", tower or Remote.levelPicture(d.id, shown), UDim2.new(1, 0, 1, -10), nil, theme).Parent = preview
		-- Says it's the next level's look, not what stands in town now (Kegan took a ×4 Sky Tower's
		-- Vanguard Tower picture for its current look, 2026-12-14).
		local tag = Ui.new("Frame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Color3.fromHex("#263238"), ZIndex = 2, Parent = preview }, {
			Ui.corner(8),
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
		})
		Ui.text({ Text = (if canUp then "NEXT: " else "") .. (becomes or `Lvl {shown}`), TextSize = 20, TextColor3 = Color3.fromHex("#ffca28"), Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 2, Parent = tag })
		if canUp then
			add(12)
			pips(list, order, lvl, maxL)
		end
		if k > 1 and boost > 0 then
			-- The merge bonus, as a gold pill (.merge-boost).
			add(26)
			local text = `🧩 ×{k} · {data.mergeGain(d)} +{math.floor(boost * 100 + 0.5)}%`
			local row = Ui.new("Frame", { Name = "Boost", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, Parent = list })
			Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(Ui.textWidth(text, 16) + 24, 26), BackgroundColor3 = Color3.fromHex("#ffd54f"), Parent = row }, {
				Ui.corner(12),
				Ui.text({ Text = text, TextSize = 16, TextColor3 = Color3.fromHex("#4e342e"), Size = UDim2.fromScale(1, 1) }),
			})
		end
		if canUp and max then
			add(40)
			Ui.text({ Text = "⭐ Max level", TextSize = 26, TextColor3 = Color3.fromHex("#ef6c00"), Size = UDim2.new(1, 0, 0, 40), LayoutOrder = order, Parent = list })
		elseif canUp then
			-- Each stat: now ➜ next level, the new value in green.
			local RH = 46
			local th = #rows * RH + 8
			if #rows > 0 then
				add(th)
			end
			local tbl = Ui.new("Frame", { Visible = #rows > 0, Name = "Stats", LayoutOrder = order, Size = UDim2.new(1, 0, 0, th), BackgroundColor3 = Ui.WHITE, Parent = list }, {
				Ui.corner(14),
				Ui.stroke(2, Ui.EDGE),
			})
			-- (The new values' column is as wide as the longest: each "75 ➜" sits right beside its 83.)
			local newW = 0
			for _, r in rows do
				newW = math.max(newW, math.ceil(Ui.textWidth(r[3], 22)) + 6)
			end
			for i, r in rows do
				local y = 4 + (i - 1) * RH
				if i % 2 == 0 then
					Ui.new("Frame", { Position = UDim2.fromOffset(6, y), Size = UDim2.new(1, -12, 0, RH), BackgroundColor3 = Color3.fromHex("#f1f6fc"), BorderSizePixel = 0, Parent = tbl }, { Ui.corner(10) })
				end
				Ui.text({ Text = r[1], Body = true, Weight = "heavy", TextSize = 19, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, y), Size = UDim2.new(0.5, -16, 0, RH), ZIndex = 2, Parent = tbl })
				local now = if r[2] ~= "" then `{r[2]}  ➜` else ""
				Ui.text({ Text = now, TextSize = 19, TextColor3 = Color3.fromHex("#37506a"), TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0.42, 0, 0, y), Size = UDim2.new(0.58, -26 - newW, 0, RH), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 2, Parent = tbl })
				Ui.text({ Text = r[3], TextSize = 22, TextColor3 = Color3.fromHex("#2e7d32"), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, y), Size = UDim2.fromOffset(newW, RH), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 2, Parent = tbl })
			end
			local shortCoins = math.max(0, cost.coins - s.coins)
			local shortParts = math.max(0, cost.parts - s.parts)
			add(56)
			local label = `⬆ Upgrade  🪙 {Ui.commas(cost.coins)}` .. (if cost.parts > 0 then `  ⚙️ {cost.parts}` else "")
			local shadow = Ui.buy({ Name = "UpgradeBuy", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 56), Parent = list }, label, "green", function()
				local ok = Remote.act("upgradeBuilding", b.uid)
				if not ok and (shortCoins > 0 or shortParts > 0) then
					ctx.open("need", if shortCoins > 0 then { res = "coins", missing = shortCoins, what = `upgrading your {name}` } else { res = "parts", missing = shortParts, what = `upgrading your {name}` })
				end
			end, 23)
			if shortCoins > 0 or shortParts > 0 then
				-- The web greys it a little (saturate .55) and adds a Need line under it.
				local g = (shadow :: any).Face:FindFirstChildOfClass("UIGradient")
				if g then
					g.Color = Ui.seq("#9fcf86", "#5f9a5f")
				end
				local parts = {}
				if shortCoins > 0 then
					table.insert(parts, `🪙 {Ui.commas(shortCoins)}`)
				end
				if shortParts > 0 then
					table.insert(parts, `⚙️ {shortParts}`)
				end
				add(48)
				local need = Ui.new("TextButton", { Name = "Short", Text = "", AutoButtonColor = false, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = Ui.WHITE, Parent = list }, {
					Ui.corner(12),
					Ui.stroke(2, Ui.EDGE),
				})
				Ui.text({ Text = `Need {table.concat(parts, "  ")}  ➜`, TextSize = 20, TextColor3 = Ui.INK, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), Parent = need })
				need.Activated:Connect(function()
					ctx.open("need", if shortCoins > 0 then { res = "coins", missing = shortCoins, what = `upgrading your {name}` } else { res = "parts", missing = shortParts, what = `upgrading your {name}` })
				end)
			end
		end
		-- The Themed Street it's on, and what would make it one.
		local streetCard, streetH = StreetCard.new(list, order + 1, s, b, function()
			ctx.open("shop")
		end)
		if streetCard then
			add(streetH)
		end
		-- Colour themes: its own colours, then a swatch per theme.
		add(52)
		local strip = Ui.new("Frame", { Name = "Themes", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1, Parent = list }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		-- (The Inferno theme only once it's theirs: the Catacombs' prize, shared/Inferno. Nine
		-- swatches with it: a touch smaller, so the row still fits a phone.)
		local Inferno = require(ReplicatedStorage.Shared:WaitForChild("Inferno")) :: any
		local hellShown = Inferno.unlocked(Players.LocalPlayer) or b.tint == Inferno.ID
		local DOT = if hellShown then 36 else 40
		(strip:FindFirstChildOfClass("UIListLayout") :: UIListLayout).Padding = UDim.new(0, if hellShown then 6 else 8)
		local function dot(i: number, id: string?, color: string, icon: string?): TextButton
			local sel = b.tint == id
			local btn = Ui.new("TextButton", {
				Text = icon or "",
				TextSize = 22,
				LayoutOrder = i,
				AutoButtonColor = false,
				Size = UDim2.fromOffset(DOT, DOT),
				BackgroundColor3 = Color3.fromHex(color),
				Parent = strip,
			}, { Ui.round(), Ui.stroke(2, if sel then Color3.fromHex("#ff8f00") else Ui.BLACK, if sel then 0 else 0.82) })
			if sel then
				Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 10, 1, 10), BackgroundTransparency = 1, ZIndex = 0, Parent = btn }, {
					Ui.round(),
					Ui.stroke(3, Color3.fromHex("#ff8f00"), 0.65),
				})
			end
			btn.Activated:Connect(function()
				Remote.act("setBuildingTint", b.uid, id)
			end)
			return btn
		end
		dot(0, nil, "#ffffff", "🎨")
		for i, t in cityLook.COLOR_THEMES do
			if t.id ~= Inferno.ID or hellShown then
				local btn = dot(i, t.id, if t.id == NeonTown.ID then "#ffffff" else t.c)
				if t.id == NeonTown.ID then
					-- (Its two main neon colours, not its dark walls: that dot read as Noir's.)
					Ui.gradient(NeonTown.PAIRS[1][1], NeonTown.PAIRS[1][2]).Parent = btn
				end
			end
		end
		-- The Neon Owl's Rave button, for the DJ only (Rave.luau).
		if d.id == "club" then
			order += 1
			local rh = Rave.button(list, order, ctx.close)
			h += if rh > 0 then rh + GAP else 0
		end
		if data.takesDriver(d) then
			order += 1
			h += driverBox(list, order, s, b, d, picking, function(on: boolean)
				picking = on
				show()
			end) + GAP
		end
		-- The sheet hugs what's in it, as the web's panel, up to the screen's height.
		limit.MaxSize = Vector2.new(limit.MaxSize.X, 61 + 10 + h + 14)
	end
	show = draw
	draw()
	local conn = Remote.changed:Connect(draw)
	overlay.Destroying:Connect(function()
		conn:Disconnect()
	end)
	return overlay
end

return Upgrade
