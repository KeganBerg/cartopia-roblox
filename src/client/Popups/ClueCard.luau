--!strict
-- The card a quest or a clue opens on the maps (the world map in client/Popups/Warp, Velora's in
-- client/Popups/CityMap): what it is, the clue in full, and one button to warp to the nearest place
-- the player can (shared/MapHints), and GUIDE ME: an arrow and a line along the roads to follow there
-- (client/GuideMe; Kegan, 2026-12-28). Before 2026-12-28 a badge only flashed its clue past in a toast.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local GuideMe = require(script.Parent.Parent.GuideMe)

local Card = {}

export type Offer = { note: string?, to: string?, name: string? }
export type Info = {
	icon: string,
	name: string,
	text: string,
	x: number,
	z: number,
	r: number?,
	at: { x: number, z: number }?,
	timed: boolean?,
}

local TITLE, TEXT = 23, 18
local PAD, DISC = 14, 44
local BUTTON_H = 46
Card.MAX_W = 620

-- What the card's foot offers for a spot: a warp close by, or a word on why not.
function Card.offer(h: Info, found: (id: string) -> boolean, me: Vector2?): Offer
	if h.timed then
		return { note = "⏱️ Against the clock, so no warping!" }
	end
	local ok, stop = pcall(function()
		local Hints = require(ReplicatedStorage.Shared.MapHints) :: any
		local P = require(ReplicatedStorage.Shared.Places) :: any
		local at = h.at or h
		return Hints.nearest(Hints.stops(P, found), at.x, at.z, me and me.X, me and me.Y)
	end)
	if ok and stop then
		return { to = stop.to, name = stop.name }
	end
	return { note = if h.r then "You're close! Search the purple circle." else "You're close! It's right around here." }
end

-- How tall `text` is, wrapped to `width` (counted word by word, a shade narrow: Roblox breaks a line a
-- touch sooner than the words measure).
local function textHeight(text: string, size: number, width: number): number
	local lines, x = 1, 0
	local gap = Ui.textWidth("a a", size, Ui.HEAVY_ENUM) - Ui.textWidth("aa", size, Ui.HEAVY_ENUM)
	for _, word in string.split(Ui.translate(text), " ") do
		local w = Ui.textWidth(word, size, Ui.HEAVY_ENUM)
		if x > 0 and x + gap + w > width * 0.97 then
			lines += 1
			x = w
		else
			x += (if x > 0 then gap else 0) + w
		end
	end
	return lines * math.ceil(size * 1.22)
end

-- How tall a card `w` wide is for a spot.
function Card.height(h: Info, w: number): number
	return PAD + 28 + 4 + textHeight(h.text, TEXT, w - PAD * 3 - DISC - 8) + 10 + BUTTON_H + PAD
end

-- Draws it. props: where (Position, AnchorPoint, ZIndex, Parent); its size is w by Card.height.
function Card.draw(h: Info, w: number, props: { [string]: any }, offer: Offer, onGo: (to: string, name: string) -> (), onClose: () -> (), onGuide: () -> ()): TextButton
	local tall = Card.height(h, w)
	local z = props.ZIndex or 12
	-- (A button, so a tap on it doesn't fall through to the map.)
	local card = Ui.new("TextButton", { Name = "ClueCard", Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(w, tall), BackgroundColor3 = Ui.WHITE }, {
		Ui.corner(18),
		Ui.stroke(3, Color3.fromHex("#5e35b1")),
	}) :: TextButton
	for k, v in props do
		if k ~= "Parent" then
			(card :: any)[k] = v
		end
	end
	card.ZIndex = z
	card:SetAttribute("NoMotion", true)
	local pic = Ui.new("Frame", { Name = "Pic", Position = UDim2.fromOffset(PAD, PAD), Size = UDim2.fromOffset(DISC, DISC), BackgroundColor3 = Color3.fromHex("#ede7f6"), ZIndex = z + 1, Parent = card }, {
		Ui.round(),
		Ui.stroke(2.5, Color3.fromHex("#b39ddb")),
	})
	Ui.text({ Name = "Icon", Text = h.icon, TextSize = 25, Size = UDim2.fromScale(1, 1), ZIndex = z + 2, Parent = pic })
	local left = PAD * 2 + DISC
	local room = w - left - PAD - 44
	Ui.text({ Name = "Title", Text = h.name, TextSize = Ui.fitSize(h.name, TITLE, room, 14), TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(left, PAD), Size = UDim2.fromOffset(room, 28), ZIndex = z + 1, Parent = card })
	local textH = tall - PAD * 2 - 28 - 4 - 10 - BUTTON_H
	Ui.text({ Name = "Clue", Text = h.text, Body = true, Weight = "heavy", TextSize = TEXT, TextColor3 = Color3.fromHex("#37506a"), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(left, PAD + 32), Size = UDim2.fromOffset(w - left - PAD, textH), ZIndex = z + 1, Parent = card })
	Ui.closeButton({ Name = "CloseCard", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(34, 34), ZIndex = z + 1, Parent = card }, onClose)
	-- The foot: the warp, then GUIDE ME (STOP while it's guiding them there); a word when there's neither.
	local hint = h :: any
	local x, top = left, tall - PAD - BUTTON_H
	local guiding = hint.id ~= nil and GuideMe.id() == hint.id
	local guide = hint.id ~= nil and (guiding or GuideMe.can(hint))
	local GAP = 10
	local gw = if guide then math.ceil(Ui.textWidth(if guiding then "Stop guide" else "Guide me", 20)) + 44 else 0
	if offer.to then
		local words = `Warp to {offer.name}`
		local bw = math.min(w - left - PAD - (if guide then gw + GAP else 0), math.ceil(Ui.textWidth(words, 20)) + 44)
		Ui.buy({ Name = "WarpClose", Position = UDim2.fromOffset(x, top), Size = UDim2.fromOffset(bw, BUTTON_H - 4), ZIndex = z + 1, Parent = card }, words, "garage", function()
			onGo(offer.to :: string, offer.name :: string)
		end, Ui.fitSize(words, 20, bw - 28, 12))
		x += bw + GAP
	end
	if guide then
		Ui.buy({ Name = "Guide", Position = UDim2.fromOffset(x, top), Size = UDim2.fromOffset(gw, BUTTON_H - 4), ZIndex = z + 1, Parent = card }, if guiding then "Stop guide" else "Guide me", if guiding then "broke" else "green", function()
			if guiding then
				GuideMe.stop()
				onClose()
			else
				GuideMe.go(hint)
				onGuide()
			end
		end, 20)
	elseif offer.note then
		Ui.text({ Name = "Note", Text = offer.note, TextSize = 19, TextColor3 = Color3.fromHex("#5e35b1"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(left, top), Size = UDim2.fromOffset(w - left - PAD, BUTTON_H), ZIndex = z + 1, Parent = card })
	end
	card.Parent = props.Parent
	return card
end

return Card
