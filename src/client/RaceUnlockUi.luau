--!strict
-- What a campaign boss win gives, drawn for the Race menu (shared/RaceUnlocks; Kegan's pick,
-- 2026-12-22): the Ready card's WIN TO UNLOCK strip before a boss race, and the Campaign map's
-- bar naming the next boss and exactly what beating them gives (their chapter's trophy and their
-- car, which then goes on sale in the Cars menu's Rivals tab).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local data = require(Game.data) :: any
local RaceUnlocks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaceUnlocks")) :: any
local Ui = require(script.Parent.Ui)
local Thumb = require(script.Parent.Thumb)
local CarStand = require(script.Parent.CarStand)
local TrophyPic = require(script.Parent.TrophyPic) :: any

local RaceUnlockUi = {}

local INK = Color3.fromHex("#14213d")

-- One prize chip: a picture on the left (drawn by `pic` into a square of side h) and its words.
local function chip(parent: Instance, order: number, h: number, words: string, light: boolean, pic: (box: Frame, size: number) -> (), weight: number?): Frame
	local c = Ui.new("Frame", {
		Name = "Prize" .. order,
		LayoutOrder = order,
		Size = UDim2.new(weight or 1, 0, 1, 0),
		BackgroundColor3 = if light then Ui.WHITE else Color3.fromHex("#2d4380"),
		ZIndex = 21,
		Parent = parent,
	}, { Ui.corner(12), Ui.stroke(if light then 2.5 else 0, INK) })
	c:SetAttribute("Flat", true)
	local box = Ui.new("Frame", { Name = "Pic", Position = UDim2.fromOffset(4, 0), Size = UDim2.fromOffset(h * 1.3, h), BackgroundTransparency = 1, ZIndex = 22, Parent = c })
	pic(box, h)
	local size = math.clamp(math.floor(h * 0.34), 12, 17)
	Ui.text({
		Name = "Words",
		Text = words,
		Body = true,
		Weight = "heavy",
		TextSize = size,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if light then INK else Ui.WHITE,
		Position = UDim2.fromOffset(h * 1.3 + 8, 0),
		Size = UDim2.new(1, -(h * 1.3 + 12), 1, 0),
		ZIndex = 22,
		Parent = c,
	})
	return c
end

-- The chapter's trophy, at the grade a win would give at least (bronze), or the one it has.
local function trophyPic(ci: number, grade: number): (Frame, number) -> ()
	return function(box: Frame, size: number)
		TrophyPic.draw(box, RaceUnlocks.BOSSES[ci].kind, math.max(1, grade), math.floor(size * 1.25), UDim2.fromScale(0.5, 0.5), { z = 22 })
	end
end

local function carPic(ci: number): (Frame, number) -> ()
	return function(box: Frame, size: number)
		local _, model = RaceUnlocks.boss(data, ci)
		local v = Thumb.new("Cars", model, UDim2.fromScale(1, 1), Color3.fromHex(RaceUnlocks.BOSSES[ci].paint))
		v.ZIndex = 22
		CarStand.put(v, box, { aspect = 1.4 })
	end
end

-- The prize chips for beating chapter ci's boss, in a row filling `row`.
local function prizes(row: Frame, ci: number, h: number, light: boolean)
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center, Parent = row })
	local p = RaceUnlocks.prizes(data, ci)
	local n = if p.track then 3 else 2
	local gap = 8 * (n - 1)
	local function sized(c: Frame, k: number)
		c.Size = UDim2.new(k, -gap * k, 1, 0)
	end
	sized(chip(row, 1, h, `Chapter {ci} trophy`, light, trophyPic(ci, 1)), if p.track then 0.3 else 0.42)
	sized(chip(row, 2, h, `{p.car} for sale`, light, carPic(ci)), if p.track then 0.38 else 0.58)
	if p.track then
		sized(chip(row, 3, h, `{p.track} track`, light, function(box: Frame, size: number)
			Ui.text({ Text = "🏁", TextSize = math.floor(size * 0.7), Size = UDim2.fromScale(1, 1), ZIndex = 22, Parent = box })
		end), 0.32)
	end
end

-- Is this campaign race (which = { chapter = 0-based, race = 0-based }) a boss race still to win?
function RaceUnlockUi.bossRace(campaign: any, which: any): number?
	if type(which) ~= "table" or type(which.chapter) ~= "number" or type(which.race) ~= "number" then
		return nil
	end
	local ci = which.chapter + 1
	if which.race ~= data.CAMPAIGN_RACES - 1 or not RaceUnlocks.BOSSES[ci] or RaceUnlocks.beaten(data, campaign, ci) then
		return nil
	end
	return ci
end

-- The Ready card's yellow WIN TO UNLOCK strip for chapter ci's boss race, at pos, size.
function RaceUnlockUi.strip(parent: Instance, pos: UDim2, size: UDim2, ci: number, small: boolean): Frame
	local h = size.Y.Offset
	local bar = Ui.new("Frame", { Name = "WinToUnlock", Position = pos, Size = size, BackgroundColor3 = Ui.WHITE, ZIndex = 20, Parent = parent }, {
		Ui.corner(14),
		Ui.stroke(2.5, INK),
		Ui.gradient("#fff3b0", "#ffd54a"),
	})
	bar:SetAttribute("Flat", true)
	local labelW = if small then 74 else 96
	Ui.text({ Name = "Head", Text = "WIN TO\nUNLOCK", TextSize = if small then 15 else 19, TextColor3 = Ui.WHITE, Stroke = 2.5, StrokeColor = INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0, labelW, 1, 0), ZIndex = 21, Parent = bar })
	local row = Ui.new("Frame", { Name = "Row", Position = UDim2.fromOffset(labelW + 14, 5), Size = UDim2.new(1, -(labelW + 20), 1, -10), BackgroundTransparency = 1, ZIndex = 21, Parent = bar })
	prizes(row, ci, h - 10, true)
	return bar
end

-- The Campaign map's bar: BEAT <boss> and what it gives, with a button (RACE, or OPEN for a
-- chapter that's still locked). All seven beaten: the trophies' tally instead.
function RaceUnlockUi.nextBar(parent: Instance, pos: UDim2, size: UDim2, campaign: any, small: boolean, button: { text: string, go: () -> () }?): Frame
	local h = size.Y.Offset
	local bar = Ui.new("Frame", { Name = "NextUnlock", Position = pos, Size = size, BackgroundColor3 = Ui.WHITE, ZIndex = 20, Parent = parent }, {
		Ui.corner(16),
		Ui.stroke(3, INK),
		Ui.gradient("#22356a", "#16244d"),
	})
	bar:SetAttribute("Flat", true)
	local ci = RaceUnlocks.nextBoss(data, campaign)
	local btnW = if small then 100 else 150
	if button then
		Ui.buy({ Name = "Go", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(btnW, h - 18), ZIndex = 21, Parent = bar }, button.text, "green", button.go, if small then 20 else 26)
	end
	local right = if button then btnW + 20 else 10
	if not ci then
		local golds = 0
		for i = 1, #RaceUnlocks.BOSSES do
			if RaceUnlocks.grade(data, campaign, i) == 3 then
				golds += 1
			end
		end
		Ui.text({ Name = "Done", Text = `All {#RaceUnlocks.BOSSES} bosses beaten!   {golds} of {#RaceUnlocks.BOSSES} gold trophies`, TextSize = if small then 17 else 22, TextColor3 = Color3.fromHex("#ffe36a"), Stroke = 2.5, StrokeColor = INK, TextWrapped = true, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -(right + 14), 1, 0), ZIndex = 21, Parent = bar })
		return bar
	end
	local labelW = if small then 86 else 120
	local bossName = RaceUnlocks.boss(data, ci)
	Ui.text({ Name = "Head", Text = `BEAT {string.upper(bossName)}`, TextSize = if small then 15 else 19, TextColor3 = Color3.fromHex("#ffe36a"), Stroke = 2.5, StrokeColor = INK, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0, labelW, 1, 0), ZIndex = 21, Parent = bar })
	local row = Ui.new("Frame", { Name = "Row", Position = UDim2.fromOffset(labelW + 18, 8), Size = UDim2.new(1, -(labelW + 18 + right), 1, -16), BackgroundTransparency = 1, ZIndex = 21, Parent = bar })
	prizes(row, ci, h - 16, false)
	return bar
end

return RaceUnlockUi
