--!strict
-- The TOWN RANK page (shared/TownRanks; the look Kegan approved 2027-01-02): every rank from Roadside
-- to Metropolis along the top (ticked once reached, gold for the town's own, blue for the next),
-- what the next one asks for with a bar for each, what it pays, and GO, which opens the right menu
-- for the first thing still missing. Tapping another rank shows that one. Opened by the town's name
-- at the top of the screen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Icons = require(script.Parent.Parent.Icons) :: any
local Remote = require(script.Parent.Parent.Remote)
local RankTiles = require(script.Parent.Parent.RankTiles)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TownRanks = require(Shared:WaitForChild("TownRanks")) :: any
local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
local store = require(Shared.Game:WaitForChild("store")) :: any

local Panel = {}
Panel.id = "townrank"

local PANEL_W, PANEL_H = 960, 486
local PAD = 18
local LADDER_H = 112
local ROW_H, ROW_GAP = 58, 9
local GREEN = Color3.fromHex("#2fb344")

local NEED_PIC = { kinds = "stall", homes = "home", upgraded = "levelup", level = "star" }
local function needWords(n: any): string
	if n.id == "kinds" then
		return `{n.want} DIFFERENT SHOPS`
	elseif n.id == "homes" then
		return `{n.want} HOMES`
	elseif n.id == "upgraded" then
		return if n.want == 1 then `1 SHOP AT LEVEL {n.at}` else `{n.want} SHOPS AT LEVEL {n.at}`
	end
	return `LEVEL {n.want}`
end

local function tick(parent: Instance, size: number, at: UDim2, z: number?)
	local dot = Ui.new("Frame", { Name = "Tick", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), BackgroundColor3 = GREEN, ZIndex = z or 2, Parent = parent }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
	Icons.draw("check", dot, math.floor(size * 0.6), Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
end

function Panel.open(ctx: any, _arg: any): Instance
	local overlay, _, body = Ui.panel(ctx.gui, "TOWN RANK", { width = PANEL_W, height = PANEL_H, onClose = ctx.close, bodyPadding = PAD, bodyTop = 16 })
	-- (Laid out in fixed units across the width the menu gets on this screen.)
	local W = math.min(Ui.panelWidth(ctx.gui, PANEL_W), PANEL_W) - PAD * 2
	local content = Ui.new("Frame", { Name = "Content", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = body })
	local picked: number? = nil
	local drawn = ""

	local function draw(force: boolean?)
		local s = store.useGame.getState()
		local rank = TownRanks.rank(s)
		local ready = TownRanks.ready(s)
		local sel = picked or math.min(rank + 1, TownRanks.TOP)
		local needs = TownRanks.needs(s, sel)
		local key = `{rank} {ready} {sel}`
		for _, n in needs do
			key ..= ` {n.have}`
		end
		if key == drawn and not force then
			return
		end
		drawn = key
		content:ClearAllChildren()

		-- The ladder.
		local n = TownRanks.TOP + 1
		local gap = 10
		local tw = math.floor((W - gap * (n - 1)) / n)
		local left = math.floor((W - (tw * n + gap * (n - 1))) / 2)
		for i = 0, TownRanks.TOP do
			local x = left + i * (tw + gap)
			local ahead = i > rank + 1
			local tile = Ui.new("TextButton", { Name = `Rank{i}`, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(tw, LADDER_H - 26), BackgroundColor3 = Ui.WHITE, Parent = content }, {
				Ui.corner(14),
				Ui.stroke(if i == sel then 4 else 3, if i == sel then Color3.fromHex("#2263d6") else Ui.LINE),
			})
			tile:SetAttribute("Flat", true)
			local c = if i == rank then { "#ffe27a", "#ffc531" } elseif i == rank + 1 then { "#d9ecff", "#a9d2ff" } elseif ahead then { "#dbe4f0", "#cdd9e8" } else { "#ffffff", "#eef5ff" }
			Ui.gradient(c[1], c[2]).Parent = tile
			local pic = Icons.picture(if ahead then `rank{i}off` else `rank{i}`, tile, 74) :: GuiObject
			pic.AnchorPoint = Vector2.new(0.5, 1)
			pic.Position = UDim2.new(0.5, 0, 1, -5)
			if i <= rank then
				tick(tile, 24, UDim2.new(1, -3, 0, 3), 3)
			end
			local name = string.upper(TownRanks.name(i))
			Ui.text({ Name = `Name{i}`, Text = name, Body = true, Weight = "heavy", TextSize = Ui.fitSize(name, 16, tw + 4, 11, Enum.Font.BuilderSansExtraBold), TextColor3 = Ui.INK, Position = UDim2.fromOffset(x - 4, LADDER_H - 22), Size = UDim2.fromOffset(tw + 8, 20), Parent = content })
			if i > 0 then
				Ui.onTap(tile, function()
					picked = i
					draw()
				end)
			else
				tile.Active = false
			end
		end

		-- What the picked rank asks for.
		local top = LADDER_H + 16
		local LW = math.floor(W * 0.53)
		local lower = ROW_H * 4 + ROW_GAP * 3
		local r = TownRanks.LIST[sel]
		-- (Village asks for three things, the rest four: the rows fill the same height.)
		local rowH = math.floor((lower - ROW_GAP * (#needs - 1)) / #needs)
		for i, need in needs do
			local done = need.done or sel <= rank
			local row = Ui.new("TextButton", { Name = `Need_{need.id}`, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(0, top + (i - 1) * (rowH + ROW_GAP)), Size = UDim2.fromOffset(LW, rowH), BackgroundColor3 = Ui.WHITE, Parent = content }, { Ui.corner(14), Ui.stroke(3, Ui.LINE) })
			row:SetAttribute("Flat", true)
			local pic = Icons.picture(NEED_PIC[need.id], row, 42) :: GuiObject
			pic.AnchorPoint = Vector2.new(0.5, 0.5)
			pic.Position = UDim2.new(0, 36, 0.5, 0)
			local barW = LW - 72 - 84
			-- (The words and the bar as one group in the row's middle.)
			Ui.text({ Name = "Words", Text = needWords(need), Body = true, Weight = "heavy", TextSize = 19, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 72, 0.5, -21), Size = UDim2.fromOffset(barW, 22), Parent = row })
			local bar = Ui.new("Frame", { Name = "Bar", Position = UDim2.new(0, 72, 0.5, 6), Size = UDim2.fromOffset(barW, 14), BackgroundColor3 = Color3.fromHex("#c3d0e1"), BorderSizePixel = 0, Parent = row }, { Ui.round(), Ui.stroke(2, Ui.LINE) })
			local share = if done then 1 else need.have / need.want
			if share > 0 then
				local fill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(share, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = bar }, { Ui.round(), Ui.gradient("#8bea55", "#43b82f") })
				Ui.barFill(fill, 14)
			end
			if done then
				tick(row, 30, UDim2.new(1, -42, 0.5, 0))
			else
				Ui.text({ Name = "Count", Text = `{need.have}/{need.want}`, TextSize = 24, TextColor3 = Ui.INK, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -42, 0.5, 0), Size = UDim2.fromOffset(78, 30), Parent = row })
				Ui.onTap(row, function()
					RankTiles.go(ctx, s, need, data)
				end)
			end
		end

		-- What it pays, and the button.
		local rx = LW + 20
		local RW = W - rx
		local title = `{string.upper(r.name)} PRIZES`
		Ui.text({ Name = "PrizesTitle", Text = title, TextSize = Ui.fitSize(title, 30, RW - 8, 20), Stroke = 2.5, StrokeColor = Ui.LINE, Position = UDim2.fromOffset(rx, top), Size = UDim2.fromOffset(RW, 32), Parent = content })
		local BTN = ROW_H
		local mine = sel <= rank
		local tilesTop = top + 42
		local tilesH = lower - 42 - (if mine then 0 else BTN + 14)
		local holder = Ui.new("Frame", { Name = "Prizes", BackgroundTransparency = 1, Position = UDim2.fromOffset(rx, tilesTop), Size = UDim2.fromOffset(RW, tilesH), Parent = content })
		RankTiles.row(holder, RankTiles.prizes(sel - 1, sel), RW, tilesH, 10, 160)
		if not mine then
			local claim = ready > rank and sel <= ready
			Ui.buy({ Name = "Go", Position = UDim2.fromOffset(rx, top + lower - BTN), Size = UDim2.fromOffset(RW, BTN), Parent = content }, if claim then "COLLECT" else "GO", "green", function()
				if claim then
					-- (The moment itself, over the town: Popups/TownRank.)
					ctx.close();
					(require(script.Parent.Parent.Popups.TownRank) :: any).offer(ctx, true)
					return
				end
				local now = store.useGame.getState()
				for _, need in TownRanks.needs(now, sel) do
					if not need.done then
						RankTiles.go(ctx, now, need, data)
						return
					end
				end
				-- (All of its own needs are met, but a rank before it isn't.)
				picked = nil
				draw()
			end, 28)
		end
	end
	draw(true)
	local conn = Remote.changed:Connect(function()
		if content.Parent then
			draw()
		end
	end)
	overlay.Destroying:Connect(function()
		conn:Disconnect()
	end)
	return overlay
end

return Panel
