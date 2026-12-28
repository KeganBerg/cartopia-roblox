--!strict
-- The "Jackpot burst" reward card (Kegan's pick, 2026-12-21, for the purchase splash; the look
-- every reward pop-up is moving to): a gold frame round a warm stage whose golden rays turn behind
-- the prize (client/RarityBg), a banner dropping on across the top, the car itself (its real
-- model) springing up big in the middle with its name, then every other thing won as a chunky tile
-- (its exact picture, client/RewardPic) whose number counts up, confetti, and one big button. Kept
-- calm (Kegan: "seems busy"): everything on one centre line, no extra tags. No car: a big gem with
-- its count is the hero. Shrunk to fit a phone; Reduced Motion (or the emulator) shows it settled.
--
--   Jackpot.show(ctx, { head = "Purchase successful!", cars = { "scatto" }, tiles = {
--       { pic = "bucks", value = 400 }, { pic = "crate:diamond", label = "x2" },
--       { pic = "title", words = "Town of the Week", weight = 1.8 } } }, onClose)
--
-- Users: Popups/Bought (purchases), Popups/TownPrize (Top Towns weekly prize).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local data = require(Game.data) :: any
local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion)
local Icons = require(script.Parent.Parent.Icons)
local Thumb = require(script.Parent.Parent.Thumb) :: any
local RewardPic = require(script.Parent.Parent.RewardPic) :: any
local Juice = require(script.Parent.Parent.Juice)
local RarityBg = require(script.Parent.Parent.RarityBg) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local Kit = require(script.Parent.Kit)

local Jackpot = {}

export type Tile = {
	pic: string, -- a RewardPic kind ("bucks", "coin", "parts", "crate:<id>", ...) or "title"
	value: number?, -- counts up to this
	label: string?, -- or this, as it is ("x2")
	words: string?, -- or words filling the tile (a title)
	emoji: string?, -- RewardPic's fallback picture
	colors: { string }?, -- top, bottom, side
	weight: number?, -- width against the others (1)
	-- or its own picture (an aura's orb, a trophy) drawn into the tile's face at size, centred on at;
	-- a returned connection is cut when the card closes.
	draw: ((face: Frame, size: number, at: UDim2) -> RBXScriptConnection?)?,
}
export type Opts = {
	head: string,
	banner: { string }?,
	cars: { string }?,
	gems: number?, -- the hero when there's no car
	coins: number?, -- or coins as the hero, when they're the whole prize
	-- or a hero of its own (a campaign chapter's trophy): drawn into the hero's box (w x h), its
	-- name under it; a returned connection is cut when the card closes.
	-- (swatch: a paint's colour, as a dot beside the name.)
	hero: { draw: (box: Frame, w: number, h: number) -> RBXScriptConnection?, name: string, swatch: string? }?,
	tiles: { Tile }?,
	button: string?,
	-- or two buttons side by side; `go` runs once the card has closed (a tap beside the card only
	-- closes it).
	buttons: { { text: string, kind: string?, go: (() -> ())? } }?,
	-- The buttons stand inside the card instead of over its bottom edge (the race prizes: Kegan,
	-- 2026-12-28), with an optional quiet line above them.
	inside: boolean?,
	note: string?,
	sound: (() -> ())?,
}

-- A gloss fading out downwards.
local FADE = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })

-- Big white words with a thick dark outline (the game's Roblox-style labels).
local function outlined(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local p: { [string]: any } = { Text = text, TextSize = size, TextColor3 = Ui.WHITE, Stroke = math.max(2, math.floor(size / 11)), StrokeColor = Ui.LINE, ZIndex = 5, Parent = parent }
	for k, v in props or {} do
		p[k] = v
	end
	return Ui.text(p)
end

-- A chunky block: a face in two colours standing on its darker side, a soft gloss across its top.
local function block(parent: Instance, name: string, at: UDim2, size: UDim2, top: string, bottom: string, side: string, radius: number, z: number): (Frame, Frame)
	local shadow, face = Ui.shadowed({ Name = name, AnchorPoint = Vector2.new(0.5, 0), Position = at, Size = size, ZIndex = z, Parent = parent }, {
		radius = radius,
		drop = 6,
		color = Ui.WHITE,
		baseColor = Color3.fromHex(side),
	})
	face.ZIndex = z
	Ui.gradient(top, bottom).Parent = face
	Ui.new("Frame", { Name = "Gloss", Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -20, 0, math.min(28, size.Y.Offset * 0.36)), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = z, Parent = face }, {
		Ui.corner(math.max(6, radius - 6)),
		Ui.new("UIGradient", { Rotation = 90, Transparency = FADE }),
	})
	return shadow, face
end

-- The reward tiles' colours: top, bottom, side.
local TILE = {
	bucks = { "#76d8ff", "#2a8fe0", "#1a5fa6" },
	coin = { "#ffd75a", "#f0a21a", "#b26b08" },
	parts = { "#c9d4dc", "#7d8f9c", "#4b5a66" },
	title = { "#b688ff", "#6b3fd6", "#45249a" },
	crate = { "#9fe8ff", "#4a7fe0", "#2b4c9a" },
}
Jackpot.TILE = TILE

-- The banner's colours: top, bottom, side (gold, silver and bronze for a podium place).
local BANNER = {
	blue = { "#6fe8ff", "#2f8df0", "#1c55a8" },
	gold = { "#ffe066", "#f5a312", "#b8680a" },
	silver = { "#f1f5f9", "#a9b6c4", "#6b7a8a" },
	bronze = { "#f3b27a", "#c46a2c", "#7e3d12" },
}
Jackpot.BANNER = BANNER

-- ── Motion ───────────────────────────────────────────────────────────────────────────────────────

-- Pops g in after `delay`, from `from` (0 = from nothing) with a small overshoot.
local function popLater(g: GuiObject, delay: number, from: number?, time: number?)
	if not Motion.live() then
		return
	end
	local s = Motion.scaleOf(g)
	s.Scale = from or 0
	-- (Hidden till then: one popping down from bigger mustn't sit there big first.)
	local was = g.Visible
	g.Visible = false
	task.delay(delay, function()
		if g.Parent then
			g.Visible = was
			Motion.tween(s, time or 0.45, { Scale = 1 }, "Back")
		end
	end)
end

-- The number on a tile (or the gem hero) counting up from 0, easing out, with a pulse as it lands.
local function countUp(label: TextLabel, value: number, delay: number)
	label.Text = Ui.commas(value)
	if not Motion.live() or value <= 0 then
		return
	end
	label.Text = "0"
	local landed = false
	Motion.loop(label, function(t: number)
		if landed then
			return
		end
		local k = math.clamp((t - delay) / 0.9, 0, 1)
		label.Text = Ui.commas(math.floor(value * (1 - (1 - k) ^ 4) + 0.5))
		if k >= 1 then
			landed = true
			local s = Motion.scaleOf(label)
			s.Scale = 1.25
			Motion.tween(s, 0.35, { Scale = 1 }, "Back")
		end
	end)
end

-- A hero that is a car as it's owned or won: look = { color, finish, stripe, mods, panels, skin }.
function Jackpot.carHero(model: string, look: any): (box: Frame, w: number, h: number) -> RBXScriptConnection?
	return function(box: Frame, w: number, h: number): RBXScriptConnection?
		local v = Thumb.car(model, UDim2.fromScale(1, 1), { color = look.color, finish = look.finish, stripe = look.stripe }, nil, look.mods, look.panels, nil, look.skin, nil, function(m: Model)
			local vp = m:FindFirstAncestorOfClass("ViewportFrame")
			if vp then
				Thumb.pose(vp, m, { yaw = 30, pitch = 14, aspect = w / h, fill = 0.96, middle = true })
			end
		end)
		v.ZIndex = 4
		v.Parent = box
		return nil
	end
end

-- ── The card ─────────────────────────────────────────────────────────────────────────────────────

local RIBBON = 34 -- how far the banner stands above the card

function Jackpot.show(ctx: any, o: Opts, onClose: () -> ()): Instance
	local overlay: Instance
	local conns: { RBXScriptConnection } = {}
	local function close()
		if Kit.closing(overlay) then
			return
		end
		for _, c in conns do
			c:Disconnect()
		end
		Kit.dismiss(overlay)
		onClose()
	end
	overlay = Kit.overlay(ctx, false, close)
	task.delay(0.25, function()
		if overlay.Parent ~= nil then
			if o.sound then
				o.sound()
			else
				Sfx.rescue.fanfare(true)
			end
		end
	end)
	local cars = o.cars or {}
	local gems = o.coins or o.gems or 0
	local tiles = o.tiles or {}
	-- A title that's the whole prize is the hero itself (the gems' big picture used to stand there,
	-- over a "0").
	if not o.hero and #cars == 0 and gems == 0 and tiles[1] and tiles[1].words then
		local won = tiles[1]
		o = table.clone(o)
		o.hero = {
			name = won.words :: string,
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				RewardPic.draw("title", won.emoji or "👑", box, math.min(w, h) - 40, UDim2.fromScale(0.5, 0.5), 5)
				return nil
			end,
		}
		tiles = table.clone(tiles)
		table.remove(tiles, 1)
	end
	-- (A wide tile, the title's, counts as more than one.)
	local units = 0
	for _, t in tiles do
		units += t.weight or 1
	end

	-- Wide enough for the cars side by side and for the tiles at a good size (unit 128 or more).
	local W = math.max(640, #cars * 250 + 80, math.ceil(units * 128 + (#tiles - 1) * 16 + 60))
	local HERO_Y, HERO_H = 62, 226
	local NAME_Y = HERO_Y + HERO_H
	local TILE_Y, TILE_H = NAME_Y + 72, 128
	local BTN_H = 66
	local BTN_OVER = if o.inside then 0 else 26 -- how far the button stands below the card
	local h = if #tiles > 0 then TILE_Y + TILE_H + 62 else NAME_Y + 112
	local NOTE_H = if o.note then 40 else 0
	local BTN_FOOT = 32 -- (inside: from the button to the card's edge)
	if o.inside then
		h = (if #tiles > 0 then TILE_Y + TILE_H + 18 else NAME_Y + 66) + NOTE_H + BTN_H + BTN_FOOT
	end

	-- Shrunk to fit the screen (a phone), never grown.
	local hud = (ctx.gui :: Instance):FindFirstChildOfClass("UIScale") :: UIScale?
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local hs = if hud then hud.Scale else 1
	local fit = math.min(1, (view.X / hs - 24) / (W + 10), (view.Y / hs - 36) / (h + RIBBON + BTN_OVER + 14))
	local holder = Ui.new("Frame", { Name = "JackpotFit", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, math.floor((RIBBON - BTN_OVER) * fit / 2)), Size = UDim2.fromOffset(W, h), BackgroundTransparency = 1, ZIndex = 2, Parent = overlay })
	Ui.new("UIScale", { Scale = fit, Parent = holder })

	-- The gold frame, standing on its darker side, slamming in on a soft flash.
	local card, face = Ui.shadowed({ Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, h), ZIndex = 2, Parent = holder }, {
		radius = 32,
		drop = 10,
		color = Ui.WHITE,
		colors = "gold",
		baseColor = Color3.fromHex("#b8680a"),
		class = "TextButton",
	})
	face.Selectable = false
	if Motion.live() then
		local s = Motion.scaleOf(card)
		s.Scale = 0.35
		Motion.tween(s, 0.5, { Scale = 1 }, "Back")
		local flash = Ui.new("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#fff6d8"), BackgroundTransparency = if Motion.calmFlash() then 0.88 else 0.5, BorderSizePixel = 0, ZIndex = 30, Parent = overlay })
		Motion.tween(flash, 0.45, { BackgroundTransparency = 1 }, "Quad")
		task.delay(0.5, function()
			flash:Destroy()
		end)
	end

	-- The stage: warm orange to deep red, golden rays turning behind the prize.
	local stage = Ui.new("Frame", { Name = "Stage", Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 1, -20), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 2, Parent = face }, {
		Ui.corner(24),
	})
	Ui.new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#ffb73a")),
			ColorSequenceKeypoint.new(0.5, Color3.fromHex("#f0582a")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#9a1c3a")),
		}),
		Parent = stage,
	})
	-- (The rays turn round the middle of the prize itself: a car or another hero's box stands higher
	-- than the gems do, and several cars stand over their names.)
	local mid = if o.hero or #cars == 1 then HERO_H / 2 - 24 elseif #cars > 1 then 93 else HERO_H / 2
	local focus = Vector2.new(0.5, (HERO_Y + mid - 10) / (h - 20))
	local bg = RarityBg.new(stage, { corner = 24, focus = focus, ownBase = true })
	bg:show({ rank = "legendary", color = Color3.fromHex("#ffe27a") })

	-- The banner across the top edge, dropping on.
	local head = o.head
	local headSize = 40
	while headSize > 28 and Ui.textWidth(head, headSize) + 120 > W - 20 do
		headSize -= 2
	end
	local bc = o.banner or BANNER.blue
	local bw = math.min(W - 20, Ui.textWidth(head, headSize) + 120)
	local bannerSlot = Ui.new("Frame", { Name = "BannerSlot", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6, Parent = face })
	local banner, bannerFace = block(bannerSlot, "Banner", UDim2.new(0.5, 0, 0, -RIBBON), UDim2.fromOffset(bw, 74), bc[1], bc[2], bc[3], 22, 6)
	outlined(bannerFace, head, headSize, { Name = "Title", Size = UDim2.fromScale(1, 1), ZIndex = 7 })
	if Motion.live() then
		bannerSlot.Position = UDim2.fromOffset(0, -70)
		task.delay(0.22, function()
			Motion.tween(bannerSlot, 0.4, { Position = UDim2.fromOffset(0, 0) }, "Quint")
		end)
		popLater(banner, 0.22, 1.5, 0.45)
	end


	-- The hero: the car(s) springing up from the stage, or a big gem for a gem pack.
	local rise = Ui.new("Frame", { Name = "Hero", Position = UDim2.fromOffset(0, HERO_Y), Size = UDim2.new(1, 0, 0, HERO_H + 60), BackgroundTransparency = 1, ZIndex = 4, Parent = face })
	local heroBox = Ui.new("Frame", { Name = "Box", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4, Parent = rise })
	local landAt = 0.45
	if Motion.live() then
		rise.Position = UDim2.fromOffset(0, HERO_Y + 70)
		task.delay(landAt, function()
			Motion.tween(rise, 0.55, { Position = UDim2.fromOffset(0, HERO_Y) }, "Quint")
		end)
	end
	local heroPop = Ui.new("Frame", { Name = "Pop", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, 0, 0, HERO_H + 60), BackgroundTransparency = 1, ZIndex = 4, Parent = heroBox })
	popLater(heroPop, landAt, 0.15, 0.55)

	local function carPicture(id: string, parent: Instance, w: number, hgt: number)
		local def = data.carDef(id)
		local ok, vp = pcall(function()
			return Thumb.car(id, UDim2.fromScale(1, 1), { color = (def.colors or { "#1a1a1a" })[1] }, nil, nil, nil, nil, nil, nil, function(m: Model)
				local vpNow = m:FindFirstAncestorOfClass("ViewportFrame")
				if vpNow then
					Thumb.pose(vpNow, m, { yaw = 30, pitch = 14, aspect = w / hgt, fill = 0.96, middle = true })
				end
			end)
		end)
		if ok and vp then
			vp.ZIndex = 4
			vp.Parent = parent
		else
			Ui.text({ Text = "🚗", TextSize = math.floor(hgt * 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = parent })
		end
	end

	local heroLabel: TextLabel? = nil
	local nameY = NAME_Y
	if o.hero then
		local box = Ui.new("Frame", { Name = "Own", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -12), Size = UDim2.fromOffset(440, HERO_H - 24), BackgroundTransparency = 1, ZIndex = 4, Parent = heroPop })
		local conn = o.hero.draw(box, 440, HERO_H - 24)
		if conn then
			table.insert(conns, conn)
		end
		local size = 40
		while size > 26 and Ui.textWidth(o.hero.name, size) > W - 100 do
			size -= 2
		end
		local dot = if o.hero.swatch then 56 else 0
		local nameLabel = outlined(face, o.hero.name, size, { Name = "HeroName", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, dot / 2, 0, nameY), Size = UDim2.new(1, -40 - dot, 0, 48) })
		if o.hero.swatch then
			local sw = Ui.new("Frame", { Name = "Swatch", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -Ui.textWidth(o.hero.name, size) / 2 - 7, 0, nameY + 24), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = Color3.fromHex(o.hero.swatch), ZIndex = 5, Parent = face }, { Ui.round(), Ui.stroke(4, Ui.WHITE) })
			popLater(sw, landAt + 0.4, 0.5, 0.4)
		end
		popLater(nameLabel, landAt + 0.4, 0.5, 0.4)
	elseif #cars == 1 then
		local box = Ui.new("Frame", { Name = "Car", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -12), Size = UDim2.fromOffset(440, HERO_H - 24), BackgroundTransparency = 1, ZIndex = 4, Parent = heroPop })
		carPicture(cars[1], box, 440, HERO_H - 24)
		local name = data.carDef(cars[1]).name
		local size = 40
		while size > 26 and Ui.textWidth(name, size) > W - 100 do
			size -= 2
		end
		local nameLabel = outlined(face, name, size, { Name = "CarName", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, nameY), Size = UDim2.new(1, -40, 0, 48) })
		popLater(nameLabel, landAt + 0.4, 0.5, 0.4)
	elseif #cars > 1 then
		-- Side by side, each with its own name under it.
		local cw, ch = 236, 150
		local gap = 12
		local x0 = (W - (#cars * cw + (#cars - 1) * gap)) / 2
		for i, id in cars do
			local box = Ui.new("Frame", { Name = `Car{i}`, Position = UDim2.fromOffset(x0 + (i - 1) * (cw + gap), 18), Size = UDim2.fromOffset(cw, ch), BackgroundTransparency = 1, ZIndex = 4, Parent = heroPop })
			carPicture(id, box, cw, ch)
			local name = data.carDef(id).name
			local size = 22
			while size > 14 and Ui.textWidth(name, size) > cw - 8 do
				size -= 1
			end
			outlined(box, name, size, { Name = "CarName", Position = UDim2.fromOffset(0, ch + 2), Size = UDim2.new(1, 0, 0, 28) })
		end
	else
		-- No car: the gems (a gem pack) or the coins themselves are the prize, their count under them.
		if o.coins then
			RewardPic.draw("bigcoin", "", heroPop, 180, UDim2.new(0.5, 0, 0, HERO_H * 0.5), 4)
		else
			local icon = Icons.picture("bucks", heroPop, 170)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.new(0.5, 0, 0, HERO_H * 0.5)
			icon.ZIndex = 4
		end
		local count = outlined(face, Ui.commas(gems), 58, { Name = "Gems", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, nameY - 16), Size = UDim2.new(1, -40, 0, 64) })
		popLater(count, landAt + 0.35, 0.5, 0.4)
		heroLabel = count
	end


	-- The other things it paid, as tiles in one row, popping in one by one and counting up.
	local tilesAt = landAt + 0.75
	if #tiles > 0 then
		local gap = 16
		local unit = math.min(150, math.floor((W - 60 - gap * (#tiles - 1)) / units))
		local rowW = (#tiles - 1) * gap
		for _, t in tiles do
			rowW += math.floor(unit * (t.weight or 1))
		end
		local x = (W - rowW) / 2
		for i, t in tiles do
			local tw = math.floor(unit * (t.weight or 1))
			local c = t.colors or TILE[t.pic] or TILE.title
			local shadow, f = block(face, "Tile_" .. t.pic, UDim2.fromOffset(x + tw / 2, TILE_Y), UDim2.fromOffset(tw, TILE_H - 6), c[1], c[2], c[3], 20, 4)
			Ui.stroke(3, Ui.WHITE, 0.65).Parent = f
			if t.words then
				-- Words as the prize (a title): as big as fit, in the middle of the tile.
				-- Two lines (split at the space nearest the middle) when one line would need small letters.
				local text = t.words
				if Ui.textWidth(text, 30) > tw - 28 then
					local best: number? = nil
					for i = 1, #text do
						if string.sub(text, i, i) == " " and (best == nil or math.abs(i - #text / 2) < math.abs(best - #text / 2)) then
							best = i
						end
					end
					if best then
						text = string.sub(text, 1, best - 1) .. "\n" .. string.sub(text, best + 1)
					end
				end
				local function widest(s: number): number
					local w = 0
					for _, line in string.split(text, "\n") do
						w = math.max(w, Ui.textWidth(line, s))
					end
					return w
				end
				local size = 30
				while size > 16 and widest(size) > tw - 28 do
					size -= 2
				end
				outlined(f, text, size, { Name = "Words", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -16, 1, -16), TextWrapped = true })
			else
				if t.draw then
					local conn = t.draw(f, 62, UDim2.new(0.5, 0, 0, 44))
					if conn then
						table.insert(conns, conn)
					end
				else
					RewardPic.draw(t.pic, t.emoji or "🎁", f, 62, UDim2.new(0.5, 0, 0, 44), 5)
				end
				local text = t.label or Ui.commas(t.value or 0)
				local size = 30
				while size > 18 and Ui.textWidth(text, size) > tw - 28 do
					size -= 2
				end
				local amount = outlined(f, text, size, { Name = "Amount", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 77), Size = UDim2.new(1, -8, 0, 34) })
				if t.value and not t.label then
					countUp(amount, t.value, tilesAt + (i - 1) * 0.14 + 0.15)
				end
			end
			popLater(shadow, tilesAt + (i - 1) * 0.14, 0.2, 0.45)
			x += tw + gap
		end
	end
	if heroLabel then
		countUp(heroLabel, gems, landAt + 0.45)
	end

	-- The button (or two), last, standing over the card's bottom edge or inside it.
	local btnAt = tilesAt + #tiles * 0.14 + 0.15
	local list = o.buttons or { { text = o.button or "Continue" } }
	local least = if #list == 1 then 260 else 200
	local widths, rowW = {}, (#list - 1) * 18
	for i, b in list do
		widths[i] = math.max(least, Ui.textWidth(b.text, 34) + 70)
		rowW += widths[i]
	end
	local btnY = if o.inside then -BTN_FOOT - BTN_H else BTN_OVER - BTN_H
	local bx = -rowW / 2
	for i, b in list do
		local btn = Ui.buy({ Name = if i == #list then "Done" else `Button{i}`, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, bx + widths[i] / 2, 1, btnY), Size = UDim2.fromOffset(widths[i], BTN_H), ZIndex = 8, Parent = face }, b.text, b.kind or "green", function()
			if Kit.closing(overlay) then
				return
			end
			close()
			if b.go then
				b.go()
			end
		end, 34)
		btn.ZIndex = 8
		bx += widths[i] + 18
		local btnFace = btn:FindFirstChild("Face") :: GuiObject?
		if btnFace and i == #list then
			Ui.shine(btnFace, 2.2)
		end
		popLater(btn, btnAt, 0.3, 0.4)
	end
	if o.note then
		local size = 22
		while size > 15 and Ui.textWidth(o.note, size) > W - 60 do
			size -= 1
		end
		local note = outlined(face, o.note, size, { Name = "Note", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, btnY - NOTE_H), Size = UDim2.new(1, -40, 0, 26) })
		popLater(note, btnAt, 0.5, 0.4)
	end

	-- The car breathes up and down a little once it's landed.
	if Motion.live() then
		Motion.loop(heroBox, function(t: number)
			local k = math.max(0, t - landAt - 0.6)
			heroBox.Position = UDim2.fromOffset(0, -math.sin(k * 2.2) * 4 * math.min(1, k))
		end)
	end

	-- Confetti bursting out as the prize lands, then pouring from the sides.
	task.delay(landAt + 0.05, function()
		if Kit.closing(overlay) then
			return
		end
		local at = Juice.centerOf(heroPop)
		if at then
			Juice.confetti(at, { count = 70, power = 1.1 })
			Juice.sparkles(at, { count = 12, spread = 2.5 })
		end
		Juice.celebrate(2)
	end)
	return overlay
end

return Jackpot
