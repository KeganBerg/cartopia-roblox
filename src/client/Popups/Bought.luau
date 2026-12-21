--!strict
-- The purchase splash: once Roblox's prompt is paid and the server has added the pack, the
-- "Jackpot burst" card Kegan picked (2026-12-21, "doesn't look nearly exciting enough"): a gold
-- frame round a warm stage whose golden rays turn behind the prize (client/RarityBg), a blue
-- "PURCHASE SUCCESSFUL!" banner dropping on across the top, the pack's name on a dark tag, the
-- car itself (its real model) springing up big in the middle with a NEW sticker, its name, then
-- every other thing the pack paid as a chunky tile whose number counts up, confetti, and a big
-- Continue. A gem pack (no car) shows a big gem with its count as the hero. Packs paid together
-- (the last three) show together: their cars side by side, their gems, coins and parts added up.
-- Shrunk to fit a phone. Reduced Motion (or the test emulator) shows it settled.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local packs = require(ReplicatedStorage.Shared.PackNames).apply(require(Game.bucksPacks)) :: any
local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion)
local Icons = require(script.Parent.Parent.Icons)
local Remote = require(script.Parent.Parent.Remote)
local Thumb = require(script.Parent.Parent.Thumb) :: any
local Juice = require(script.Parent.Parent.Juice)
local RarityBg = require(script.Parent.Parent.RarityBg) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local Kit = require(script.Parent.Kit)

local Bought = {}

local function packName(id: string): string?
	for _, p in packs.ALL_PACKS do
		if p.id == id then
			return p.name
		end
	end
	return nil
end

-- A gloss fading out downwards.
local FADE = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })

-- Big white words with a thick dark outline (the game's Roblox-style labels).
local function outlined(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local p: { [string]: any } = { Text = text, TextSize = size, TextColor3 = Ui.WHITE, Stroke = math.max(2, math.floor(size / 9)), StrokeColor = Ui.LINE, ZIndex = 5, Parent = parent }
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
}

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

-- ── The card ─────────────────────────────────────────────────────────────────────────────────────

local RIBBON = 34 -- how far the banner stands above the card
local function show(ctx: any, rows: { any }, done: () -> ())
	local overlay: Instance
	local function close()
		if Kit.closing(overlay) then
			return
		end
		Kit.dismiss(overlay)
		-- Packs paid while this showed get their own turn.
		local now = store.useGame.getState().bought
		if now == rows then
			store.useGame.setState({ bought = {} })
		end
		done()
	end
	overlay = Kit.overlay(ctx, false, close)
	task.delay(0.25, function()
		if overlay.Parent ~= nil then
			Sfx.rescue.fanfare(true)
		end
	end)

	-- What the shown packs (the last three) paid, added up; each new car once.
	local shown = {}
	for i = math.max(1, #rows - 2), #rows do
		table.insert(shown, rows[i])
	end
	local cars: { string } = {}
	local gems, coins, parts = 0, 0, 0
	for _, r in shown do
		if r.car and not table.find(cars, r.car) then
			table.insert(cars, r.car)
		end
		gems += r.bucks or 0
		coins += r.coins or 0
		parts += r.parts or 0
	end
	local tag = if #rows > 1 then `{#rows} packs` else (packName(rows[1].pack) or "Gem pack")

	-- The tiles under the hero: gems (unless they're the hero), coins, parts.
	local tiles: { { kind: string, value: number } } = {}
	if #cars > 0 and gems > 0 then
		table.insert(tiles, { kind = "bucks", value = gems })
	end
	if coins > 0 then
		table.insert(tiles, { kind = "coin", value = coins })
	end
	if parts > 0 then
		table.insert(tiles, { kind = "parts", value = parts })
	end

	local W = math.max(640, #cars * 250 + 80)
	local HERO_Y, HERO_H = 92, 226
	local NAME_Y = HERO_Y + HERO_H
	local TILE_Y, TILE_H = NAME_Y + 64, 118
	local h = if #tiles > 0 then TILE_Y + TILE_H + 62 else NAME_Y + 112
	local BTN_H = 66
	local BTN_OVER = 26 -- how far the button stands below the card

	-- Shrunk to fit the screen (a phone), never grown.
	local hud = (ctx.gui :: Instance):FindFirstChildOfClass("UIScale") :: UIScale?
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local hs = if hud then hud.Scale else 1
	local fit = math.min(1, (view.X / hs - 24) / (W + 10), (view.Y / hs - 20) / (h + RIBBON + BTN_OVER + 14))
	local holder = Ui.new("Frame", { Name = "BoughtFit", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, math.floor((RIBBON - BTN_OVER) * fit / 2)), Size = UDim2.fromOffset(W, h), BackgroundTransparency = 1, ZIndex = 2, Parent = overlay })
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
		local flash = Ui.new("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#fff6d8"), BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = 30, Parent = overlay })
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
	local focus = Vector2.new(0.5, (HERO_Y + HERO_H * 0.5 - 10) / (h - 20))
	local bg = RarityBg.new(stage, { corner = 24, focus = focus, ownBase = true })
	bg:show({ rank = "legendary", color = Color3.fromHex("#ffe27a") })

	-- The banner across the top edge, dropping on.
	local head = "Purchase successful!"
	local headSize = 42
	local bw = math.min(W - 20, Ui.textWidth(head, headSize) + 80)
	local bannerSlot = Ui.new("Frame", { Name = "BannerSlot", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6, Parent = face })
	local banner, bannerFace = block(bannerSlot, "Banner", UDim2.new(0.5, 0, 0, -RIBBON), UDim2.fromOffset(bw, 74), "#6fe8ff", "#2f8df0", "#1c55a8", 22, 6)
	outlined(bannerFace, head, headSize, { Name = "Title", Size = UDim2.fromScale(1, 1), ZIndex = 7 })
	if Motion.live() then
		bannerSlot.Position = UDim2.fromOffset(0, -70)
		task.delay(0.22, function()
			Motion.tween(bannerSlot, 0.4, { Position = UDim2.fromOffset(0, 0) }, "Quint")
		end)
		popLater(banner, 0.22, 1.5, 0.45)
	end

	-- The pack's name on a dark tag under the banner.
	local tw = math.min(W - 120, Ui.textWidth(tag, 20) + 60)
	local tagFrame = Ui.new("Frame", { Name = "Pack", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 52), Size = UDim2.fromOffset(tw, 34), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 5, Parent = face }, {
		Ui.corner(17),
		Ui.gradient("#2a2f4a", "#161a2e"),
	})
	outlined(tagFrame, tag, 20, { Name = "PackName", TextColor3 = Color3.fromHex("#ffd84a"), Size = UDim2.fromScale(1, 1), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 })
	popLater(tagFrame, 0.4, 0.4, 0.35)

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
	if #cars == 1 then
		local box = Ui.new("Frame", { Name = "Car", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(440, HERO_H - 10), BackgroundTransparency = 1, ZIndex = 4, Parent = heroPop })
		carPicture(cars[1], box, 440, HERO_H - 10)
		local name = data.carDef(cars[1]).name
		local size = 40
		while size > 26 and Ui.textWidth(name, size) > W - 80 do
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
			local box = Ui.new("Frame", { Name = `Car{i}`, Position = UDim2.fromOffset(x0 + (i - 1) * (cw + gap), 30), Size = UDim2.fromOffset(cw, ch), BackgroundTransparency = 1, ZIndex = 4, Parent = heroPop })
			carPicture(id, box, cw, ch)
			local name = data.carDef(id).name
			local size = 22
			while size > 14 and Ui.textWidth(name, size) > cw - 8 do
				size -= 1
			end
			outlined(box, name, size, { Name = "CarName", Position = UDim2.fromOffset(0, ch + 2), Size = UDim2.new(1, 0, 0, 28) })
		end
	else
		-- A gem pack: the gems themselves are the prize, their count under them.
		local icon = Icons.picture("bucks", heroPop, 170)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.new(0.5, 0, 0, HERO_H * 0.5)
		icon.ZIndex = 4
		local count = outlined(face, Ui.commas(gems), 58, { Name = "Gems", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, nameY - 16), Size = UDim2.new(1, -40, 0, 64) })
		popLater(count, landAt + 0.35, 0.5, 0.4)
		heroLabel = count
	end

	-- A NEW sticker by the car (the server only sends a car they didn't already have).
	if #cars == 1 then
		local _, sticker = block(face, "New", UDim2.new(0.5, 170, 0, HERO_Y + 6), UDim2.fromOffset(104, 44), "#ff6a6a", "#e0263b", "#8e1020", 16, 7)
		outlined(sticker, "NEW", 28, { Size = UDim2.fromScale(1, 1), ZIndex = 8 })
		popLater(sticker.Parent :: GuiObject, landAt + 0.55, 2, 0.4)
	end

	-- The other things it paid, as tiles in one row, popping in one by one and counting up.
	local tilesAt = landAt + 0.75
	if #tiles > 0 then
		local gap = 16
		local unit = math.min(150, math.floor((W - 60 - gap * (#tiles - 1)) / #tiles))
		local rowW = #tiles * unit + (#tiles - 1) * gap
		local x = (W - rowW) / 2
		for i, t in tiles do
			local c = TILE[t.kind]
			local shadow, f = block(face, "Tile_" .. t.kind, UDim2.fromOffset(x + unit / 2, TILE_Y), UDim2.fromOffset(unit, TILE_H - 6), c[1], c[2], c[3], 20, 4)
			Ui.stroke(3, Ui.WHITE, 0.65).Parent = f
			local icon = Icons.picture(t.kind, f, 62)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.new(0.5, 0, 0, 40)
			icon.ZIndex = 5
			local size = 30
			while size > 18 and Ui.textWidth(Ui.commas(t.value), size) > unit - 16 do
				size -= 2
			end
			local amount = outlined(f, Ui.commas(t.value), size, { Name = "Amount", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 72), Size = UDim2.new(1, -8, 0, 34) })
			local at = tilesAt + (i - 1) * 0.14
			popLater(shadow, at, 0.2, 0.45)
			countUp(amount, t.value, at + 0.15)
			x += unit + gap
		end
	end
	if heroLabel then
		countUp(heroLabel, gems, landAt + 0.45)
	end

	-- The button, last, standing over the card's bottom edge.
	local btn = Ui.buy({ Name = "Continue", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, BTN_OVER - BTN_H), Size = UDim2.fromOffset(260, BTN_H), ZIndex = 8, Parent = face }, "Continue", "green", close, 34)
	btn.ZIndex = 8
	local btnFace = btn:FindFirstChild("Face") :: GuiObject?
	if btnFace then
		Ui.shine(btnFace, 2.2)
	end
	popLater(btn, tilesAt + #tiles * 0.14 + 0.15, 0.3, 0.4)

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
end
Bought.show = show

function Bought.start(ctx: any)
	local function look()
		local rows = store.useGame.getState().bought
		if type(rows) == "table" and #rows > 0 then
			Kit.push(ctx, "bought", 0, function(done)
				local now = store.useGame.getState().bought
				if type(now) ~= "table" or #now == 0 then
					done()
					return
				end
				show(ctx, now, done)
			end)
		end
	end
	Remote.changed:Connect(look)
	look()
end

return Bought
