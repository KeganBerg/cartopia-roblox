--!strict
-- The Daily Spin, as the web game's WheelPanel (ui/Wheel.tsx, wheel.css): one free spin a day on
-- a giant show wheel in a tyre shop at night (client/WheelShop, the web's scene/WheelScene.tsx).
-- The shop takes the whole screen and the camera; the odds and the Spin button sit in the dock,
-- right of the wheel on a wide screen and under it on a phone, as on the web.
--
-- The spin is rolled on the server (server/Crates spin, the web store's own spinWheel with the
-- web's odds); the wheel spins up straight away and then slows onto the slice it gave, as on the
-- web. The prize card shows what was won, on your own car for a part or a paint.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local wheel = require(Game.wheel) :: any
local crates = require(Game.crates) :: any
local raceCar = require(Game.raceCar) :: any
local Paint = require(ReplicatedStorage.Shared.Models.Paint) :: any
local WheelPicks = require(ReplicatedStorage.Shared.WheelPicks) :: any
local Client = script.Parent.Parent
local Remote = require(Client.Remote)
local Ui = require(Client.Ui)
local SkinShop = require(Client.SkinShop)
local Icons = require(Client.Icons)
local Thumb = require(Client.Thumb)
local Sfx = require(Client.Sounds.Sfx)
local WheelShop = require(Client.WheelShop)
local DayNight = require(Client.DayNight)
local Kit = require(Client.ArcadeGames.StarKit)
local Motion = require(Client.Motion)
local Pictures = require(ReplicatedStorage.Shared.Pictures) :: any
local Tex = require(ReplicatedStorage.Shared.AuraTextures) :: any

local Wheel = {}
Wheel.id = "daily"

local WHEEL = wheel.WHEEL
local N = #WHEEL
local STEP = 360 / N
local FULL_SPEED = 720 -- degrees a second
local STEP_NAME = "DailySpin"
local SCENE_STEP = "DailySpinScene"

local BG = Color3.fromHex("#120c1c")
local DOCK = Color3.fromHex("#181226")

local function mix(a: Color3, b: Color3, t: number): Color3
	return b:Lerp(a, t)
end

local function tierColor(tier: string): Color3
	return Color3.fromHex(wheel.TIER_COLOR[tier])
end

local function pct(p: number): string
	return if p < 1 then string.format("%.1f%%", p) else `{math.round(p)}%`
end

-- What a slice pays, for the odds: coins at your level, or the gems.
local function amount(s: any, level: number): string
	if s.kind == "coins" then
		return Ui.commas(wheel.wheelCoins(s.mult, level))
	elseif s.kind == "gems" or s.kind == "jackpot" then
		return tostring(s.gems)
	end
	return ""
end

local SKIN_SWATCH = (function()
	for _, s in data.SKINS do
		if s.id == "prismatic" then
			return s.swatch
		end
	end
	return data.SKINS[1] and data.SKINS[1].swatch
end)()

-- A skin's swatch (a CSS colour or gradient) as a round chip.
local function swatch(parent: Instance, css: string?, size: number, props: { [string]: any }?): Frame
	local cols = {}
	for hex in string.gmatch(css or "", "#%x%x%x%x?%x?%x?") do
		local ok, c = pcall(Color3.fromHex, hex)
		if ok then
			table.insert(cols, c)
		end
	end
	if #cols == 0 then
		table.insert(cols, Color3.fromHex("#ff4081"))
	end
	local f = Ui.new("Frame", { Name = "Swatch", Size = UDim2.fromOffset(size, size), BackgroundColor3 = cols[1], BorderSizePixel = 0 }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
	if #cols > 1 then
		local keys = {}
		for i, c in cols do
			table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#cols - 1), c))
		end
		Ui.new("UIGradient", { Color = ColorSequence.new(keys), Rotation = 45, Parent = f })
	end
	for k, v in (props or {}) :: { [string]: any } do
		(f :: any)[k] = v
	end
	SkinShop.picture(f, css)
	f.Parent = parent
	return f
end

-- A stack of n currency icons, a little offset, so a bigger prize looks bigger (Stack).
local function stack(parent: Instance, n: number, gem: boolean, size: number, z: number): Frame
	local f = Ui.new("Frame", { Name = "Stack", Size = UDim2.fromOffset(size + (n - 1) * size * 0.32, size + (n - 1) * size * 0.12), BackgroundTransparency = 1, ZIndex = z, Parent = parent })
	for i = 0, n - 1 do
		local pos = UDim2.fromOffset(i * size * 0.32, (n - 1 - i) * size * 0.12)
		if gem then
			local g = Icons.picture("bucks", f, size)
			g.Position = pos
			g.ZIndex = z + i
		else
			local c = Icons.draw("coin", f, size, nil, nil, pos)
			c.ZIndex = z + i
		end
	end
	return f
end

-- Today's exact part and paint (shared/WheelPicks), set when the panel opens.
local todayPicks: { part: any?, skin: any? } = {}

-- A part's garage icon (its slot: rims, exhaust, hood, ...).
local function modIcon(mod: string?): string
	local m = mod and data.modDef(mod)
	local slot = m and m.slot
	if slot == nil or slot == "spoiler" then
		return "mods"
	end
	return slot
end

-- The name of today's part or paint.
local function pickName(d: any): string
	if d.kind == "mod" then
		local m = data.modDef(d.mod)
		return if m then m.name else "Part"
	end
	local def = crates.skinOf(d.skin, d.part)
	return if def then def.name else "Paint"
end

-- A slice's prize as icons (SliceIcon): coins, gems, the crowned jackpot, today's part or paint.
local function sliceIcon(parent: Instance, s: any, size: number, z: number): Frame
	if s.kind == "coins" then
		return stack(parent, if s.mult < 0.5 then 1 elseif s.mult < 1 then 2 else 3, false, size, z)
	elseif s.kind == "gems" then
		return stack(parent, wheel.gemPile(s.gems), true, size, z)
	elseif s.kind == "jackpot" then
		local st = stack(parent, 3, true, size, z)
		local w, h = st.Size.X.Offset, st.Size.Y.Offset
		local f = Ui.new("Frame", { Name = "Jackpot", Size = UDim2.fromOffset(w, h + 13), BackgroundTransparency = 1, ZIndex = z, Parent = parent })
		local crown = Icons.picture("crown", f, 18)
		crown.AnchorPoint = Vector2.new(0.5, 0)
		crown.Position = UDim2.new(0.5, 0, 0, -3)
		crown.ZIndex = z + 4
		st.Position = UDim2.fromOffset(0, 11)
		st.Parent = f
		return f
	elseif s.kind == "part" then
		local f = Ui.new("Frame", { Name = "Part", Size = UDim2.fromOffset(size + 2, size + 2), BackgroundTransparency = 1, ZIndex = z, Parent = parent })
		local d = todayPicks.part
		local g = Icons.picture(modIcon(d and d.mod), f, size + 2)
		g.ZIndex = z
		return f
	end
	local d = todayPicks.skin
	local def = d and crates.skinOf(d.skin, d.part)
	return swatch(parent, if def then def.swatch else SKIN_SWATCH, size, { ZIndex = z })
end

-- The biggest text size (from big down to small) at which these words fit width x height, wrapping
-- onto more lines only where the height allows it. Long part and paint names ("Water Cannon
-- Turret") ran past their box at a fixed size; nil when even small is too big.
-- A size only counts when every word fits on a line of its own: Roblox breaks a word that's
-- wider than the box mid-word ("SUPERCHA / RGER" on Kegan's laptop, 2026-12-21).
-- (font: measure in this face at every size, else the face Ui.text picks for the size.)
local function fitSize(text: string, width: number, height: number, big: number, small: number, font: Enum.Font?): number?
	local shown = Ui.translate(text)
	for ts = big, small, -1 do
		local face = font or Ui.displayEnum(ts)
		local ok, got = pcall(TextService.GetTextSize, TextService, shown, ts, face, Vector2.new(width, 10000))
		if not ok then
			return nil
		end
		local whole = got.X <= width and got.Y <= height
		if whole then
			for word in string.gmatch(shown, "%S+") do
				local okW, w = pcall(TextService.GetTextSize, TextService, word, ts, face, Vector2.new(10000, 10000))
				if not okW or w.X > width then
					whole = false
					break
				end
			end
		end
		if whole then
			return ts
		end
	end
	return nil
end

-- One line of what was won (Prize): gems, coins, the part's name or the paint.
local function prizeLine(parent: Instance, spin: any): Frame
	local line = Ui.new("Frame", { Name = "PrizeLine", Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, LayoutOrder = 2, Parent = parent }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local d = spin.open.drop
	local gems = wheel.spinGems(spin.open)
	-- (The card's inside is 370 - 10 - 24 wide; the words share it with the icon, and a swatch.)
	local function words(text: string, beside: number)
		local room = 370 - 10 - 24 - beside - 4
		local ts = fitSize(text, room, 36, 28, 18) or 18
		Ui.text({ Text = text, TextSize = ts, Size = UDim2.fromOffset(math.min(room, Ui.textWidth(text, ts) + 4), 36), TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = 3, Parent = line })
	end
	if gems > 0 then
		Icons.picture("bucks", line, 30).LayoutOrder = 2
		words(`+{gems}`, 30 + 8)
	elseif d.kind == "coins" or d.kind == "skindupe" then
		if d.kind == "skindupe" then
			local def = crates.skinOf(d.skin, d.part)
			swatch(line, def and def.swatch, 28, { LayoutOrder = 1 })
		end
		Icons.draw("coin", line, 28).LayoutOrder = 2
		words(`+{Ui.commas(d.coins)}`, 28 + 8 + (if d.kind == "skindupe" then 28 + 8 else 0))
	elseif d.kind == "mod" then
		Icons.picture(modIcon(d.mod), line, 30).LayoutOrder = 2
		local m = data.modDef(d.mod)
		words(if m then m.name else "New part", 30 + 8)
	elseif d.kind == "skin" then
		local def = crates.skinOf(d.skin, d.part)
		swatch(line, def and def.swatch, 28, { LayoutOrder = 1 })
		words(if def then def.name else "New paint", 28 + 8)
	end
	return line
end

-- The prize on your own car (prizeLook): the part fitted, or the paint on it. Nil for the rest.
-- icon: aspect (width over height) of the box it's shown in: the car stands in the middle of it.
-- fill: how much of that box the car takes (a wheel slice's 0.75 matches its coins and gems).
-- shown: runs once the car is in its picture (a slice's stand-in comes off then).
local function prizeCar(parent: Instance, d: any, carsAt: { any }, paintUid: string?, size: UDim2?, icon: number?, shown: (() -> ())?, fill: number?): GuiObject?
	local car: any = nil
	local mods: { string }? = nil
	local skin: string? = nil
	if d.kind == "mod" then
		for _, c in carsAt do
			if c.uid == d.car then
				car = c
			end
		end
		if car then
			mods = { d.mod }
			for _, m in car.mods or {} do
				table.insert(mods :: { string }, m)
			end
		end
	elseif (d.kind == "skin" or d.kind == "skindupe") and not d.part then
		for _, c in carsAt do
			if c.uid == paintUid then
				car = c
			end
		end
		skin = d.skin
	end
	if not car then
		return nil
	end
	local function draw(): ViewportFrame
		local v = Thumb.car(car.model, size or UDim2.fromOffset(200, 130), Paint.jobOf(car), car.hat, mods or car.mods, car.panels, car.trim, skin or car.skin, car.modSkin, if icon
			then function(m: Model)
				-- (Runs before Thumb.car returns when the car is in already: its picture is m's parent.)
				local vp = m.Parent :: ViewportFrame
				Thumb.pose(vp, m, { yaw = 32, pitch = 20, aspect = icon, fill = fill or 0.75, middle = true })
				if not shown then
					return
				end
				-- Shown once its meshes and paint have loaded (at most a few seconds), so the slice never
				-- sits empty between the stand-in and the car.
				vp.Visible = false
				local done = false
				local function show()
					if not done then
						done = true
						vp.Visible = true
						shown()
					end
				end
				task.spawn(function()
					pcall(function()
						ContentProvider:PreloadAsync({ m })
					end)
					show()
				end)
				task.delay(8, show)
			end
			else nil)
		v.Name = "PrizeCar"
		v.LayoutOrder = 1
		v.Parent = parent
		return v
	end
	local v = draw()
	if mods then
		-- The part's meshes load the first time a car needs them: draw it again once they're in.
		task.spawn(function()
			Remote.meshesFor(car.model)
			if v.Parent then
				v:Destroy()
				draw()
			end
		end)
	end
	return v
end

-- The open shop's way out: only one Daily Spin at a time, so a new one first takes down any shop
-- whose panel went without saying so.
local current: (() -> ())? = nil

function Wheel.open(ctx: any): Instance
	if current then
		current()
	end
	local s0 = store.useGame.getState()
	-- Already spun today: nothing to show (the web closes the panel).
	if s0.lastDaily == store.today() then
		ctx.toast("Spun today. Back tomorrow!")
		return Ui.new("Frame", { Name = "Panel", Visible = false, Parent = ctx.gui })
	end
	local level = s0.level
	-- The HUD keeps a stand-in so it knows the panel is open; closing it closes the shop.
	local overlay = Ui.new("Frame", { Name = "Panel", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = ctx.gui })

	-- ── The shop takes the screen and the camera ────────────────────────────────────────────────
	-- The car a paint goes on: the one you drive, else your race car.
	local function paintCar(): string?
		local s = store.useGame.getState()
		local uid = s.selectedCar
		for _, c in s.cars do
			if c.uid == uid then
				return uid
			end
		end
		local rc = raceCar.raceCarOf(s.cars, s.raceCar)
		return rc and rc.uid
	end
	-- Today's exact part and paint (shared/WheelPicks: the server gives these if the wheel lands
	-- there), drawn on their slices on your own car.
	todayPicks = WheelPicks.picks(Players.LocalPlayer.UserId, store.today(), level, s0.cars, { skins = data.ownedSkins(s0), modSkins = data.ownedModSkins(s0) })
	local art: { [string]: any } = {}
	for id, d in { part = todayPicks.part, skin = todayPicks.skin } do
		art[id] = {
			name = pickName(d),
			draw = function(g: SurfaceGui)
				local box = Ui.new("Frame", { Name = "Pick", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = g }, {
					Ui.new("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center }),
				})
				local def = if d.kind == "mod" then nil else crates.skinOf(d.skin, d.part)
				-- Your car wearing it, centred on the slice (its name is on the slice beside it).
				local card = (g :: any).Adornee or g.Parent
				local aspect = if card and card:IsA("BasePart") then card.Size.X / card.Size.Y else 1.32
				-- Until the car's model reaches this player (the first open after joining can take a few
				-- seconds), the paint's swatch or the part's icon stands in the middle.
				local stand: GuiObject = if d.kind == "mod" then Icons.picture(modIcon(d.mod), g, 120) else swatch(g, def and def.swatch, 110)
				stand.AnchorPoint = Vector2.new(0.5, 0.5)
				stand.Position = UDim2.fromScale(0.5, 0.5)
				if prizeCar(box, d, s0.cars, paintCar(), UDim2.fromScale(1, 1), aspect, function()
					stand:Destroy()
				end) then
					return
				end
				stand:Destroy()
				-- No car to show it on (a part's own wrap, say): the paint's swatch, or the part's icon.
				if d.kind == "mod" then
					Icons.picture(modIcon(d.mod), box, 160)
				else
					swatch(box, def and def.swatch, 150)
				end
			end,
		}
	end
	local shop = WheelShop.build(level, art)
	local hudGui = (ctx.gui :: Instance):FindFirstAncestorOfClass("ScreenGui")
	-- The screen is laid out in the web's CSS pixels, one to a Roblox pixel (the web's own sizes).
	local gui = Ui.new("ScreenGui", { Name = "DailySpin", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = if hudGui then hudGui.Parent else ctx.gui })
	local page = Ui.new("Frame", { Name = "Screen", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	if hudGui then
		hudGui.Enabled = false
	end
	local cam, giveBack = Kit.takeCamera(WheelShop.FOV)
	-- The shop's dark air (WheelScene's fog, 13 to 30 m) and its own light, not the town's sun.
	-- The room's even ambient light is all its lighting: it shows on the first frame. (Lamps are
	-- voxel light with Lighting.Technology ShadowMap and took a second or two to build up after
	-- the camera jumped here, so the room opened dark and then brightened; see WheelShop.)
	-- (It belongs to the panel: it can't outlive the shop, DayNight.Fog.)
	local fog = { color = WheelShop.BG, near = 130, far = 300, room = { ambient = Color3.fromHex("#a4a2c0") }, owner = overlay }
	DayNight.setRaceFog(fog)

	-- ── The top bar: title, wallet, close ───────────────────────────────────────────────────────
	local top = Ui.new("Frame", { Name = "Top", Size = UDim2.new(1, 0, 0, 64), BackgroundColor3 = Color3.fromHex("#0a1e3c"), BorderSizePixel = 0, ZIndex = 20, Parent = page }, {
		Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) }) }),
	})
	local title = Ui.text({ Name = "Title", Text = "🎡 Daily Spin", TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -300, 0, 42), Shadow = 2, ShadowColor = Ui.BLACK, ShadowTransparency = 0.65, ZIndex = 21, Parent = top })
	Ui.clearTopLeft(title, 14)
	-- (The neon DAILY SPIN sign behind says it: on a phone the title sat on top of it. Studio
	-- check, 2026-12-21; Kegan's rule: no words where a visual already says it.)
	title.Visible = false
	local wallet = Ui.new("Frame", { Name = "Wallet", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -66, 0, 16), Size = UDim2.fromOffset(240, 28), BackgroundTransparency = 1, ZIndex = 21, Parent = top }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local function walletPill(order: number, gem: boolean): (Frame, TextLabel)
		local pill = Ui.new("Frame", { Size = UDim2.fromOffset(80, 26), BackgroundColor3 = Color3.fromHex("#120c1c"), BackgroundTransparency = 0.3, LayoutOrder = order, ZIndex = 21, Parent = wallet }, { Ui.corner(13), Ui.stroke(2, Ui.WHITE, 0.4) })
		if gem then
			Ui.text({ Text = "💎", TextSize = 14, Position = UDim2.fromOffset(4, 3), Size = UDim2.fromOffset(18, 20), ZIndex = 21, Parent = pill })
		else
			Icons.draw("coin", pill, 18, nil, nil, UDim2.fromOffset(4, 4)).ZIndex = 21
		end
		local t = Ui.text({ Text = "", TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(26, 0), Size = UDim2.new(1, -30, 1, 0), ZIndex = 21, Parent = pill })
		return pill, t
	end
	local coinPill, coinText = walletPill(1, false)
	local gemPill, gemText = walletPill(2, true)
	local function refreshWallet()
		local s = store.useGame.getState()
		local c, g = Ui.compact(s.coins), Ui.compact(s.bucks)
		Ui.setText(coinText, c)
		Ui.setText(gemText, g)
		coinPill.Size = UDim2.fromOffset(Ui.textWidth(c, 15) + 38, 26)
		gemPill.Size = UDim2.fromOffset(Ui.textWidth(g, 15) + 38, 26)
	end
	refreshWallet()
	Ui.closeButton({ Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 9), Size = UDim2.fromOffset(42, 42), ZIndex = 21, Parent = top }, ctx.close)

	-- ── The dock: the odds and Spin ─────────────────────────────────────────────────────────────
	local phase = "idle"
	local wide = true
	local dock: Frame? = nil
	local go: TextButton? = nil
	local goText = "Spin"
	local function setGo(text: string, on: boolean)
		goText = text
		local b = go
		if not b then
			return
		end
		Ui.setText(b:FindFirstChild("Label") :: TextLabel, text)
		local grad = b:FindFirstChildOfClass("UIGradient")
		if grad then
			grad.Color = if on then Ui.seq("#66bb6a", "#2e7d32") else Ui.seq("#6c9a6e", "#33573a")
		end
	end
	local spin: () -> ()

	-- Prize Cards (Kegan picked 2026-12-18): a crate's "possible items" grid, four cards to a row,
	-- the rarest first. Each card is tinted its rarity, shows the exact prize big (today's part
	-- or paint on your own car, the coin or gem pile), its amount or name under it, and the
	-- chance in a pill in the corner. The legendary card has a slow light sweep. Right of the
	-- wheel on a wide screen, under it on a tall one; the cards shrink to fit a short screen.
	local TOP = 64 -- the title bar
	local GAP_IN = 10 -- the box's padding round the cards
	local function sliceText(s: any): string
		local text = amount(s, level)
		if text == "" then
			local d = if s.kind == "part" then todayPicks.part else todayPicks.skin
			text = if d then pickName(d) elseif s.kind == "part" then "Part" else "Paint"
		end
		return text
	end
	-- The dock's measures for this screen.
	type Plan = { w: number, cardW: number, cardH: number, gap: number, headH: number, headTs: number, spinH: number, oddsH: number }
	local function plan(vp: Vector2, isWide: boolean): Plan
		local short = vp.Y < 500
		local gap = if short then 6 else 8
		local headH = if short then 24 else 30
		local spinH = if short then 48 else 60
		local cardW, cardH
		if isWide then
			local room = vp.Y - TOP - 16 - (8 + spinH) - GAP_IN * 2 - headH - gap
			cardH = math.clamp(math.floor(room / 2), 84, 132)
			cardW = math.clamp(math.floor(cardH * 0.78), 72, 104)
		else
			local w = math.min(460, vp.X - 16)
			cardW = math.floor((w - GAP_IN * 2 - gap * 3) / 4)
			cardH = math.floor(cardW * 1.22)
		end
		local w = cardW * 4 + gap * 3 + GAP_IN * 2
		local oddsH = GAP_IN * 2 + headH + cardH * 2 + gap
		return { w = w, cardW = cardW, cardH = cardH, gap = gap, headH = headH, headTs = if short then 16 else 20, spinH = spinH, oddsH = oddsH }
	end
	-- Rarest first; the same rarity by smaller chance first.
	local RANK = { legendary = 1, epic = 2, rare = 3, uncommon = 4, common = 5 }
	local function ranked(): { any }
		local list = table.clone(WHEEL)
		table.sort(list, function(a: any, b: any)
			local ra, rb = RANK[a.tier] or 9, RANK[b.tier] or 9
			if ra ~= rb then
				return ra < rb
			end
			local pa, pb = wheel.wheelPct(a), wheel.wheelPct(b)
			if pa ~= pb then
				return pa < pb
			end
			return a.id < b.id
		end)
		return list
	end
	local DARK = Color3.fromHex("#140e22")
	-- The room every tile keeps clear inside its edge, all round (its outline takes 2 to 3 of it).
	local INSET = 7
	local tweens: { Tween } = {}
	-- The prize itself, big, centred in its box.
	-- (Returns the part or paint when it's shown on your car.)
	local function prizeArt(box: Frame, s: any, size: number): any?
		local function centre(g: GuiObject)
			g.AnchorPoint = Vector2.new(0.5, 0.5)
			g.Position = UDim2.fromScale(0.5, 0.5)
		end
		if s.kind == "coins" or s.kind == "gems" then
			local n = if s.kind == "gems" then wheel.gemPile(s.gems) elseif s.mult < 0.5 then 1 elseif s.mult < 1 then 2 else 3
			-- As big as the box allows: a pile is 1 + 0.32 icons wide per extra coin or gem.
			local boxW = box.Size.X.Offset
			local icon = math.floor(math.min(size * (if n == 1 then 0.92 else 0.82), boxW * 0.92 / (1 + (n - 1) * 0.32)))
			centre(stack(box, n, s.kind == "gems", icon, 12))
			return nil
		elseif s.kind == "jackpot" then
			local icon = math.floor(math.min(size * 0.56, box.Size.X.Offset * 0.92 / 1.64))
			local st = stack(box, 3, true, icon, 12)
			local crownS = math.floor(icon * 0.8)
			local f = Ui.new("Frame", { Name = "Jackpot", Size = UDim2.fromOffset(st.Size.X.Offset, st.Size.Y.Offset + crownS * 0.62), BackgroundTransparency = 1, ZIndex = 12, Parent = box })
			st.AnchorPoint = Vector2.new(0, 1)
			st.Position = UDim2.fromScale(0, 1)
			st.Parent = f
			local crown = Icons.picture("crown", f, crownS)
			crown.AnchorPoint = Vector2.new(0.5, 0)
			crown.Position = UDim2.fromScale(0.5, 0)
			crown.ZIndex = 16
			centre(f)
			return nil
		end
		-- Today's part or paint, on your own car, in the middle of the tile (its icon or swatch sits
		-- in the tile's top-left corner, opposite the chance: see prizeCardFor); with no car to show
		-- it on, the icon or swatch alone.
		local d = if s.kind == "part" then todayPicks.part else todayPicks.skin
		local def = if d and d.kind ~= "mod" then crates.skinOf(d.skin, d.part) else nil
		if d and prizeCar(box, d, s0.cars, paintCar(), UDim2.fromScale(1, 1), box.Size.X.Offset / size, nil, 0.98) then
			return d
		end
		if s.kind == "part" then
			local g = Icons.picture(modIcon(d and d.mod), box, math.floor(size * 0.8))
			g.ZIndex = 12
			centre(g)
		else
			centre(swatch(box, if def then def.swatch else SKIN_SWATCH, math.floor(size * 0.7), { ZIndex = 12 }))
		end
		return nil
	end
	local function prizeCardFor(parent: Instance, s: any, i: number, x: number, y: number, cw: number, ch: number)
		local c = tierColor(s.tier)
		local legendary = s.tier == "legendary"
		local card = Ui.new("Frame", {
			Name = s.id,
			LayoutOrder = i,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(cw, ch),
			BackgroundColor3 = Ui.WHITE,
			ClipsDescendants = true,
			ZIndex = 10,
			Parent = parent,
		}, {
			Ui.corner(14),
			Ui.stroke(if legendary then 3 else 2, c:Lerp(Ui.WHITE, 0.2)),
			-- The rarity's colour, bright at the top and fading smoothly to the dark under the name.
			Ui.new("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, c:Lerp(Ui.WHITE, 0.12)),
					ColorSequenceKeypoint.new(0.5, c:Lerp(DARK, 0.4)),
					ColorSequenceKeypoint.new(1, c:Lerp(DARK, 0.85)),
				}),
			}),
		})
		-- The chance, in a dark pill in the top-right corner.
		local p = pct(wheel.wheelPct(s))
		local pts = if ch < 110 then 16 else 18
		local pillH = pts + 8
		local pillW = Ui.textWidth(p, pts) + 14
		local pill = Ui.new("Frame", { Name = "Odds", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -INSET, 0, INSET), Size = UDim2.fromOffset(pillW, pillH), BackgroundColor3 = Color3.fromHex("#0a0614"), BackgroundTransparency = 0.45, ZIndex = 15, Parent = card }, { Ui.corner(10) })
		Ui.text({ Text = p, TextSize = pts, TextColor3 = Color3.fromHex("#ffe066"), Size = UDim2.fromScale(1, 1), Stroke = 2, ZIndex = 16, Parent = pill })
		-- The amount or the name, big: on one line if it fits, else wrapped between words.
		local text = sliceText(s)
		local big = math.clamp(math.floor(ch * 0.17), 16, 22)
		-- (Always the cards' title face, Luckiest Guy, even under its usual 16 minimum, so a long
		-- name matches its neighbours instead of switching to Builder Sans.)
		-- (Its outline is 2 a side, inside the tile's inset. One line down to 12, so every name sits on
		-- the same line; only two long words wrap.)
		local nameW = cw - INSET * 2
		local ts = fitSize(text, nameW - 4, big + 4, big, 12, Ui.TITLE_ENUM)
		local nameH = big + 4
		local squeeze = false
		if not ts then
			nameH = math.floor(ch * 0.3)
			ts = fitSize(text, nameW - 4, nameH, big, 10, Ui.TITLE_ENUM)
			-- A long word on a small phone card: one line, shrunk to fit, never cut mid-word.
			squeeze = ts == nil
		end
		local name = Ui.text({ Name = "Name", Text = text, FontFace = Ui.TITLE, TextSize = ts or 10, TextWrapped = not squeeze, TextScaled = squeeze, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -INSET), Size = UDim2.fromOffset(nameW, nameH), Stroke = 2, ZIndex = 15, Parent = card })
		if squeeze then
			Ui.new("UITextSizeConstraint", { MaxTextSize = big, MinTextSize = 6, Parent = name })
		end
		-- The prize between the pill and the name, never under either.
		local picTop = INSET + pillH + 2
		local picH = math.max(24, ch - picTop - nameH - INSET - 3)
		-- A soft light behind the prize (the auras' glow picture: fades out well inside its square).
		local tex = Tex.glow
		if tex and tex.id ~= 0 then
			local glow = Ui.new("ImageLabel", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, picTop + picH / 2), Size = UDim2.fromOffset(cw * 1.05, cw * 1.05), BackgroundTransparency = 1, ImageColor3 = Ui.WHITE, ImageTransparency = 0.55, ScaleType = Enum.ScaleType.Stretch, ZIndex = 11, Parent = card })
			Pictures.set(glow, "Image", tex.id)
		end
		local box = Ui.new("Frame", { Name = "Art", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, picTop), Size = UDim2.fromOffset(cw - INSET * 2, picH), BackgroundTransparency = 1, ZIndex = 12, Parent = card })
		local worn = prizeArt(box, s, picH)
		if worn then
			-- Which part or paint the car is wearing: level with the chance, in the other corner.
			local bs = math.min(pillH - 2, cw - INSET * 2 - pillW - 4)
			local def = if worn.kind ~= "mod" then crates.skinOf(worn.skin, worn.part) else nil
			local badge = if worn.kind == "mod" then Icons.picture(modIcon(worn.mod), card, bs) else swatch(card, def and def.swatch, bs)
			badge.AnchorPoint = Vector2.new(0, 0.5)
			badge.Position = UDim2.fromOffset(INSET, INSET + pillH / 2)
			badge.ZIndex = 15
		end
		if legendary then
			-- A soft band of light sweeping across now and then (still with Reduced Motion).
			local sheen = Ui.new("Frame", { Name = "Sheen", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0, ZIndex = 13, Parent = card })
			local g = Ui.new("UIGradient", {
				Rotation = 25,
				Offset = Vector2.new(-1, 0),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.38, 1),
					NumberSequenceKeypoint.new(0.5, 0.62),
					NumberSequenceKeypoint.new(0.62, 1),
					NumberSequenceKeypoint.new(1, 1),
				}),
				Parent = sheen,
			})
			if Motion.reduced() then
				g.Offset = Vector2.new(-0.2, 0)
			else
				local tw = TweenService:Create(g, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 2.2), { Offset = Vector2.new(1, 0) })
				tw:Play()
				table.insert(tweens, tw)
			end
		end
		return card
	end
	local function buildDock(vp: Vector2)
		if dock then
			dock:Destroy()
		end
		for _, tw in tweens do
			tw:Cancel()
		end
		table.clear(tweens)
		local m = plan(vp, wide)
		local f = Ui.new("Frame", {
			Name = "Dock",
			AnchorPoint = if wide then Vector2.new(1, 0.5) else Vector2.new(0.5, 1),
			-- (Wide: centred in the space under the title bar, never tucked under it.)
			Position = if wide then UDim2.new(1, -16, 0.5, TOP / 2) else UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.fromOffset(m.w, m.oddsH + 8 + m.spinH),
			BackgroundTransparency = 1,
			ZIndex = 10,
			Parent = page,
		})
		local odds = Ui.new("Frame", { Name = "Odds", Size = UDim2.new(1, 0, 0, m.oddsH), BackgroundColor3 = DOCK, BackgroundTransparency = 0.12, ZIndex = 10, Parent = f }, {
			Ui.corner(18),
			Ui.stroke(2, Ui.WHITE, 0.8),
		})
		Ui.text({ Name = "Heading", Text = "Today's Prizes", TextSize = m.headTs, Position = UDim2.fromOffset(0, GAP_IN - 2), Size = UDim2.new(1, 0, 0, m.headH), Stroke = 2, ZIndex = 11, Parent = odds })
		for i, s in ranked() do
			local col, row = (i - 1) % 4, (i - 1) // 4
			prizeCardFor(odds, s, i, GAP_IN + col * (m.cardW + m.gap), GAP_IN + m.headH + row * (m.cardH + m.gap), m.cardW, m.cardH)
		end
		-- Spin: the depot's big green open button (.crate-open.wh-go).
		local _, b = Ui.button({ Name = "Spin", Position = UDim2.fromOffset(0, m.oddsH + 8), Size = UDim2.new(1, 0, 0, m.spinH), Parent = f }, "green", nil, { radius = 16, stroke = 3, strokeColor = Ui.WHITE, drop = 4, dark = 0.4, text = "Spin", textSize = if m.spinH < 56 then 24 else 28, textShadow = 2 })
		b.Activated:Connect(function()
			spin()
		end)
		dock, go = f, b
		setGo(goText, phase == "idle")
	end
	-- ── The prize card ─────────────────────────────────────────────────────────────────────────
	local prizeCard: Frame? = nil
	local function placePrize(slide: boolean)
		local glow = prizeCard
		if not glow then
			return
		end
		local vp = cam.ViewportSize
		local h = glow.Size.Y.Offset
		local w = if wide then 370 else math.min(530, vp.X - 6)
		glow.Size = UDim2.fromOffset(w, h)
		glow.AnchorPoint = if wide then Vector2.new(1, 0.5) else Vector2.new(0.5, 1)
		local home = if wide then UDim2.new(1, -11, 0.5, 0) else UDim2.new(0.5, 0, 1, -7)
		if slide then
			-- Slides in from the side on a wide screen and up from the bottom on a phone (prize-in).
			glow.Position = if wide then UDim2.new(1, w, 0.5, 0) else UDim2.new(0.5, 0, 1, h + 20)
			TweenService:Create(glow, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = home }):Play()
		else
			glow.Position = home
		end
	end

	-- ── Fitting the screen ─────────────────────────────────────────────────────────────────────
	local reserve = 0 -- pixels the dock takes off the screen's side (wide) or bottom (tall)
	local function layout()
		local vp = cam.ViewportSize
		local _, isWide = shop.camera(vp)
		wide = isWide
		-- (The neon DAILY SPIN sign only where it clears Roblox's top bar: a phone on its side
		-- counts as wide, and there the bar cut the sign in half, Studio check 2026-12-25.)
		shop.setWide(wide and vp.Y >= 560)
		Ui.setTextSize(title, if vp.Y < 500 then 16 elseif vp.X >= 900 then 24 else 20)
		-- (The cards pack to the screen, so the dock is rebuilt for each new size.)
		if phase ~= "won" or dock == nil then
			buildDock(vp)
		end
		-- The wheel keeps clear of the dock (it steps back only when the dock would cover it).
		local d = dock
		reserve = if d == nil then 0 elseif wide then d.Size.X.Offset + 16 + 8 else d.Size.Y.Offset + 10 + 8
		cam.CFrame = (shop.camera(vp, reserve))
		shop.placeSign(cam.CFrame)
		placePrize(false)
	end
	layout()
	local conns: { RBXScriptConnection } = {}
	table.insert(conns, cam:GetPropertyChangedSignal("ViewportSize"):Connect(layout))
	-- The shop lives each frame: chase lights, the flapper, the winner's glow and the confetti; the
	-- camera stays put (the town camera is paused, and nothing else may move it).
	RunService:BindToRenderStep(SCENE_STEP, Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		shop.step(math.min(dt, 0.05))
		-- (The view's width too: the fit is worked out for it, and a wider one draws the wheel small.)
		cam.FieldOfView = WheelShop.FOV
		cam.CFrame = (shop.camera(cam.ViewportSize, reserve))
	end)

	-- ── The spin ────────────────────────────────────────────────────────────────────────────────
	local angle = 0
	local clock = 0
	local spinning = false
	local carsAt = s0.cars

	local function setAngle(a: number)
		angle = a
		shop.setAngle(a)
	end
	local function stop()
		if spinning then
			spinning = false
			RunService:UnbindFromRenderStep(STEP_NAME)
		end
	end

	local function win(spin: any)
		phase = "won"
		local slice = wheel.wheelSlice(spin.slice)
		local color = if slice then tierColor(slice.tier) else Color3.fromHex("#ffd54f")
		shop.won(if slice then table.find(WHEEL, slice) else nil, color)
		Sfx.wheel.win(slice and slice.tier)
		if dock then
			dock.Visible = false
		end
		local s = store.useGame.getState()
		local paintUid = s.selectedCar
		local has = false
		for _, c in carsAt do
			has = has or c.uid == paintUid
		end
		if not has then
			local rc = raceCar.raceCarOf(carsAt, s.raceCar)
			paintUid = rc and rc.uid
		end
		-- The prize card: the render, one line, Collect, edged and glowing in the tier's colour.
		local glow = Ui.new("Frame", { Name = "Prize", Size = UDim2.fromOffset(370, 10), BackgroundColor3 = color, BackgroundTransparency = 0.75, ZIndex = 12, Parent = page }, { Ui.corner(24) })
		local card = Ui.new("Frame", { Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -10, 1, -10), BackgroundColor3 = Color3.fromHex("#140e20"), BackgroundTransparency = 0.08, ZIndex = 12, Parent = glow }, {
			Ui.corner(18),
			Ui.stroke(3, color),
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12) }),
			Ui.new("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local h = 24
		local pic = prizeCar(card, spin.open.drop, carsAt, paintUid, nil, 200 / 130, nil, 0.95)
		if pic then
			h += 130 + 8
		elseif slice then
			local box = Ui.new("Frame", { Name = "PrizeIcon", LayoutOrder = 1, Size = UDim2.fromOffset(160, 64), BackgroundTransparency = 1, ZIndex = 13, Parent = card })
			-- The icon's glow (drop-shadow 0 0 10px in the tier's colour).
			Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(72, 60), BackgroundColor3 = color, BackgroundTransparency = 0.8, ZIndex = 12, Parent = box }, { Ui.round() })
			local icon = sliceIcon(box, slice, 48, 13)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5)
			h += 64 + 8
		end
		prizeLine(card, spin)
		h += 36 + 8
		local collectHolder = Ui.new("Frame", { Name = "CollectRow", LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, Parent = card })
		local _, collect = Ui.button({ Name = "Collect", Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 46), Parent = collectHolder }, "green", function()
			ctx.close()
		end, { radius = 16, stroke = 3, strokeColor = Ui.WHITE, drop = 4, dark = 0.4, text = "Collect", textSize = 22, textShadow = 2 })
		local cg = collect:FindFirstChildOfClass("UIGradient")
		if cg then
			cg.Color = Ui.seq("#66bb6a", "#2e7d32")
		end
		h += 50
		glow.Size = UDim2.fromOffset(370, h + 10)
		prizeCard = glow
		placePrize(true)
	end

	spin = function()
		if phase ~= "idle" then
			return
		end
		phase = "spin"
		setGo("Spinning…", false)
		carsAt = store.useGame.getState().cars
		-- Spin up while the server rolls.
		local got: any = nil
		task.spawn(function()
			local r = Remote.spin()
			got = if r then r else false
		end)
		local v = 0
		local started = clock
		local peg = math.floor(angle / STEP)
		local decel: { from: number, to: number, t0: number, dur: number }? = nil
		spinning = true
		RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Last.Value, function(step: number)
			local dt = math.min(0.05, step)
			clock += dt
			local a: number
			local d = decel
			if not d then
				v = math.min(FULL_SPEED, FULL_SPEED * (clock - started) / 0.3)
				a = angle + v * dt
				if got == false then
					-- Couldn't spin (the toast says why): stop where it is.
					setAngle(a)
					stop()
					phase = "idle"
					setGo("Spin", true)
					return
				end
				if got and clock - started > 0.7 then
					local slice = 0
					for i, s in WHEEL do
						if s.id == got.slice then
							slice = i - 1
						end
					end
					local jitter = (math.random() - 0.5) * STEP * 0.6
					-- A clockwise turn that puts the slice's middle under the flapper at the top.
					local land = ((-(slice + 0.5) * STEP + jitter - a) % 360 + 360) % 360
					local dist = 360 * 3 + land
					-- Slows at the speed it had (ease-out cubic starts at 3 x dist / time), kept to a few seconds.
					decel = { from = a, to = a + dist, t0 = clock, dur = math.min(6, math.max(3.5, 3 * dist / math.max(v, 1))) }
				end
			else
				local t = math.min(1, (clock - d.t0) / d.dur)
				a = d.from + (d.to - d.from) * (1 - (1 - t) ^ 3)
				v = 3 * (d.to - d.from) / d.dur * (1 - t) ^ 2
				if t >= 1 then
					setAngle(d.to)
					stop()
					win(got)
					return
				end
			end
			setAngle(a)
			-- The flapper knocks as each peg passes.
			local p = math.floor(a / STEP)
			if p ~= peg then
				peg = p
				Sfx.wheel.tick(math.min(1, v / FULL_SPEED))
				shop.kick()
			end
		end)
	end

	-- Tapping or clicking the wheel itself spins it too, as the Spin button does.
	table.insert(conns, UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or phase ~= "idle" then
			return
		end
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
			return
		end
		local ray = cam:ScreenPointToRay(input.Position.X, input.Position.Y)
		if shop.hits(ray.Origin, ray.Direction) then
			spin()
		end
	end))

	-- A save that says today's spin is taken (spun elsewhere) while nothing is spinning: close.
	table.insert(conns, Remote.changed:Connect(function()
		refreshWallet()
		if phase == "idle" and store.useGame.getState().lastDaily == store.today() then
			ctx.close()
		end
	end))
	local closed = false
	local function closeShop()
		if closed then
			return
		end
		closed = true
		if current == closeShop then
			current = nil
		end
		for _, c in conns do
			c:Disconnect()
		end
		stop()
		for _, tw in tweens do
			tw:Cancel()
		end
		RunService:UnbindFromRenderStep(SCENE_STEP)
		gui:Destroy()
		shop.destroy()
		DayNight.endRaceFog(fog)
		giveBack()
		if hudGui then
			hudGui.Enabled = true
		end
	end
	current = closeShop
	overlay.Destroying:Connect(closeShop)
	return overlay
end

return Wheel
