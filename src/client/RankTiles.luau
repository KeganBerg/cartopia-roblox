--!strict
-- The pieces the Town Rank page (Panels/TownRank) and the rank up moment (Popups/TownRank) share:
-- what a rank pays, each as a coloured card with its picture, its number and its name.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons) :: any
local Thumb = require(script.Parent.Thumb) :: any
local TownRanks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TownRanks")) :: any

local data = require(ReplicatedStorage.Shared:WaitForChild("Game"):WaitForChild("data")) :: any

local RankTiles = {}

-- How many ordinary cards wide a car's card is.
local CAR_WIDE = 1.7

-- car: a car's id; its card is wider and shows the car itself.
export type Prize = { car: string?, pic: string, big: string, small: string, top: string, bottom: string }

local function carPrize(id: string): Prize
	return { car = id, pic = "car", big = "NEW CAR", small = string.upper(data.carDef(id).name), top = "#ffd9c2", bottom = "#ff9f7a" }
end

-- Everything the ranks after `from` up to `to` pay, added up (the shop pay is the last one's: it's
-- the whole boost at that rank).
-- (from = to: only the car, for a town that was a City before the car was made.)
function RankTiles.prizes(from: number, to: number): { Prize }
	local land = to - from
	if land == 0 then
		return { carPrize(TownRanks.car(to) :: string) }
	end
	local out: { Prize } = {
		{ pic = "coin", big = TownRanks.payText(to), small = "SHOP PAY", top = "#fff0a8", bottom = "#ffd34d" },
		{ pic = "plot", big = if land == 1 then "FREE" else tostring(land), small = if land == 1 then "LAND" else "FREE LAND", top = "#cdf7bd", bottom = "#8fe07c" },
		{ pic = "bucks", big = Ui.commas(TownRanks.gems(from, to)), small = "GEMS", top = "#cfeaff", bottom = "#8fcaff" },
	}
	for i = from + 1, to do
		local car = TownRanks.LIST[i].car
		if car then
			table.insert(out, carPrize(car))
		end
		local title = TownRanks.LIST[i].title
		if title then
			table.insert(out, { pic = "crown", big = string.upper(title), small = "TITLE", top = "#e6d6ff", bottom = "#bb97ff" })
		end
	end
	return out
end

-- One card, w by h, its picture, number and name as one group in its middle. (`sizes`: the letter
-- sizes the whole row shares, so its numbers and names stand on one line.)
function RankTiles.card(parent: Instance, p: Prize, w: number, h: number, at: UDim2, sizes: { number }): Frame
	local card = Ui.new("Frame", { Name = "Prize", Position = at, Size = UDim2.fromOffset(w, h), BackgroundColor3 = Ui.WHITE, Parent = parent }, {
		Ui.corner(14),
		Ui.stroke(3, Ui.LINE),
		Ui.gradient(p.top, p.bottom),
	})
	local pic = math.floor(math.min(h * 0.38, w * 0.6))
	local bigSize, smallSize = sizes[1], sizes[2]
	local bigH, smallH = bigSize + 2, smallSize + 2
	local gap = math.floor(h * 0.045)
	local top = math.floor((h - (pic + gap + bigH + gap + smallH)) / 2)
	local icon: GuiObject
	if p.car then
		-- (The car's picture takes the room above it too: it's wider than it's tall.)
		local size = Vector2.new(w - 12, top + pic - 5)
		icon = Thumb.car(p.car, UDim2.fromOffset(size.X, size.Y), { color = data.carDef(p.car).colors[1] }, nil, nil, nil, nil, nil, nil, function(m: Model)
			local view = m:FindFirstAncestorOfClass("ViewportFrame")
			if view then
				Thumb.pose(view, m, { yaw = 56, pitch = 12, aspect = size.X / size.Y, fill = 0.96, middle = true })
			end
		end)
		icon.Parent = card
	else
		icon = Icons.picture(p.pic, card, pic) :: GuiObject
	end
	icon.Name = "Pic"
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, if p.car then 5 else top)
	Ui.text({ Name = "Big", Text = p.big, TextSize = bigSize, Stroke = 2.5, StrokeColor = Ui.LINE, Position = UDim2.fromOffset(0, top + pic + gap), Size = UDim2.new(1, 0, 0, bigH), Parent = card }):SetAttribute("TitleFace", true)
	Ui.text({ Name = "Small", Text = p.small, Body = true, Weight = "heavy", TextSize = smallSize, TextColor3 = Ui.INK, Position = UDim2.fromOffset(0, top + pic + gap + bigH + gap), Size = UDim2.new(1, 0, 0, smallH), Parent = card })
	return card
end

-- How many ordinary cards wide a row is, without its gaps.
local function units(prizes: { Prize }): number
	local n = 0
	for _, p in prizes do
		n += if p.car then CAR_WIDE else 1
	end
	return n
end

-- How wide a row of these is when an ordinary card is `w` wide.
function RankTiles.rowWidth(prizes: { Prize }, w: number, gap: number): number
	return math.ceil(units(prizes) * w) + gap * (#prizes - 1)
end

-- A row of them, centred in `width`, `gap` apart; each at most `most` wide (a car's, CAR_WIDE times that).
function RankTiles.row(parent: Instance, prizes: { Prize }, width: number, h: number, gap: number, most: number): { Frame }
	local w = math.min(most, math.floor((width - gap * (#prizes - 1)) / units(prizes)))
	local function wide(p: Prize): number
		return if p.car then math.floor(w * CAR_WIDE) else w
	end
	local x = math.floor((width - RankTiles.rowWidth(prizes, w, gap)) / 2)
	local big, small = math.floor(h * 0.21), math.floor(math.clamp(h * 0.11, 14, 18))
	for _, p in prizes do
		big = Ui.fitSize(p.big, big, wide(p) - 20, 14)
		small = Ui.fitSize(p.small, small, wide(p) - 12, 10, Enum.Font.BuilderSansExtraBold)
	end
	local out = {}
	for _, p in prizes do
		table.insert(out, RankTiles.card(parent, p, wide(p), h, UDim2.fromOffset(x, 0), { big, small }))
		x += wide(p) + gap
	end
	return out
end

-- A rank's skyline with its middle in the middle of `spot`. (The skylines stand on the bottom of
-- their pictures, tools/icons/build.mjs: how tall each is and how far its middle is below its
-- picture's, in parts of the picture's width.)
local TALL = { 0.35, 0.35, 0.38, 0.47, 0.55, 0.68, 0.84, 0.92 }
local BELOW = { 0.277, 0.277, 0.26, 0.215, 0.177, 0.113, 0.03, -0.008 }
function RankTiles.skyline(rank: number, spot: Instance, w: number, h: number): GuiObject
	local size = math.floor(math.min(w, h / TALL[rank + 1]))
	local pic = Icons.picture(`rank{rank}`, spot, size) :: GuiObject
	pic.AnchorPoint = Vector2.new(0.5, 0.5)
	pic.Position = UDim2.new(0.5, 0, 0.5, math.round(-BELOW[rank + 1] * size))
	return pic
end

-- The next thing to do for a need: opens the right menu.
function RankTiles.go(ctx: any, s: any, need: any, data: any)
	if need.id == "kinds" then
		-- The cheapest kind of shop they haven't got that their level can buy.
		local have: { [string]: boolean } = {}
		for _, b in s.buildings do
			have[b.def] = true
		end
		local best: any = nil
		for _, d in data.BUILDINGS do
			if TownRanks.isShop(d) and not d.event and not d.parked and not have[d.id] and d.unlockLevel <= s.level and (d.bucks or 0) == 0 and (best == nil or d.price < best.price) then
				best = d
			end
		end
		ctx.open("shop", if best then best.id else nil)
	elseif need.id == "homes" then
		ctx.open("shop", "house")
	elseif need.id == "upgraded" then
		-- The shop closest to the level asked for.
		local best: any, bestLevel = nil, 0
		for _, b in s.buildings do
			local level = data.buildingLevel(b)
			if TownRanks.isShop(data.buildingDef(b.def)) and level < need.at and level > bestLevel then
				best, bestLevel = b, level
			end
		end
		if best then
			ctx.open("upgrade", best.uid)
		else
			ctx.open("shop")
		end
	else
		ctx.open("goals")
	end
end

return RankTiles
