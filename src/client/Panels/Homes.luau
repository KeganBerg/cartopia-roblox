--!strict
-- The HOMES menu (at the HOMES desk in a home tower's lobby, client/HomeDesk, and the map's HOME
-- button): rent or buy a Shop Loft, City Apartment or Sky Penthouse (shared/Homes, Kegan's prices),
-- and for the home you have, GO HOME, FURNISH and who may come in.
-- arg: { furnish = true } opens straight on your home's bar (as from the map); { tower = key } from
-- a buy ring (client/HomeRings): renting or buying puts the flat in that tower.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Homes = require(Shared:WaitForChild("Homes")) :: any
local Game = Shared:WaitForChild("Game")
local store = require(Game.store) :: any
local Ui = require(script.Parent.Parent.Ui)
local HomePics = require(script.Parent.Parent.HomePics)
local HomeView = require(script.Parent.Parent.HomeView) :: any
local HomeStreet = require(Shared:WaitForChild("HomeStreet")) :: any

local HomesPanel = {}
HomesPanel.id = "homes"

local CHIPS = {
	loft = { "🏪 Over the shops", "🛏️ 1 room", "🪟 Small balcony", "📦 40 items" },
	cafe = { "☕ Over a cafe", "🛏️ 1 room", "🌿 Plants and shelves", "📦 50 items" },
	market = { "🧺 Over a market", "🧱 Brick and steel", "🛏️ Open plan", "📦 60 items" },
	neon = { "🌃 Over a neon shop", "💜 Neon lights", "🛏️ 1 room", "📦 70 items" },
	apartment = { "🏙️ High in a tower", "🛏️ 3 rooms", "🌇 Big balcony", "📦 90 items" },
	duplex = { "👗 Over a boutique", "🏢 2 floors", "🛏️ Bedroom upstairs", "📦 110 items" },
	townhouse = { "🏛️ Old Town", "🏢 3 floors", "📚 Study on top", "📦 130 items" },
	penthouse = { "👑 Top floor", "🛁 Hot tub", "🌇 Roof terrace", "📦 160 items" },
	villa = { "🏙️ Top of a tall tower", "🏊 Indoor pool", "🌇 Roof terrace", "📦 200 items" },
	crown = { "👑 Tallest towers", "🚗 Car lift and garage", "🚁 Helipad", "📦 250 items" },
}
-- Card rows: chip rows (two of 28 + a gap) and each button.
local CHIPS_H = 62
local BUTTON_H = 54
local function title(id: string): string
	local t = Homes.TIERS[id]
	return if t then t.name else ""
end
local DOOR = { open = "🚪 OPEN TO ALL", friends = "👥 FRIENDS ONLY", locked = "🔒 LOCKED" }
local NEXT_DOOR = { open = "friends", friends = "locked", locked = "open" }

local function commas(n: number): string
	local s = tostring(math.floor(n))
	while true do
		local k
		s, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then
			break
		end
	end
	return s
end

local function left(seconds: number): string
	local d = math.floor(seconds / 86400)
	if d >= 1 then
		return `{d} DAY{if d == 1 then "" else "S"} LEFT`
	end
	local h = math.max(1, math.floor(seconds / 3600))
	return `{h} HOUR{if h == 1 then "" else "S"} LEFT`
end

local function remote(): RemoteFunction?
	local r = ReplicatedStorage:FindFirstChild("Cartopia")
	return r and r:FindFirstChild("Homes") :: RemoteFunction?
end

function HomesPanel.ask(op: string, a: any?, b: any?): (any, string?)
	local r = remote()
	if not r then
		return nil, "Homes aren't open yet"
	end
	local ok, res, why = pcall(r.InvokeServer, r, op, a, b)
	if not ok then
		return nil, "Try again"
	end
	return res, why
end

-- A price button: label on the left, price on the right (the mockup's RENT / BUY bars).
local function priceButton(parent: Instance, order: number, colours: string, label: string, price: string, after: string?, onClick: () -> ()): (Frame, TextButton)
	local shadow, face = Ui.button({ Name = label, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 54), Parent = parent }, colours, onClick, { radius = 14, drop = 4 })
	-- (Eight homes share the row now, so the cards are narrower: the price gets two thirds.)
	Ui.text({ Name = "Label", Text = label, TextSize = if #label > 5 then 19 else 24, Stroke = 2.5, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.34, -14, 1, 0), Parent = face })
	local holder = Ui.new("Frame", { Name = "Price", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0.66, -8, 1, 0), Parent = face }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Ui.text({ Name = "Amount", Text = price, TextSize = 24, Stroke = 2.5, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), LayoutOrder = 1, Parent = holder })
	if after then
		Ui.text({ Name = "After", Text = after, TextSize = 15, Stroke = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), LayoutOrder = 2, Parent = holder })
	end
	return shadow, face
end

function HomesPanel.open(ctx: any, arg: any): Instance
	local overlay, _, body = Ui.panel(ctx.gui, "HOMES", { width = 980, height = 660, onClose = ctx.close })
	local view: any = nil
	local level = 1
	local busy = false

	local content = Ui.new("Frame", { Name = "Content", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = body })

	local function render()
		for _, c in content:GetChildren() do
			c:Destroy()
		end
		local s = store.useGame.getState()
		level = s.level or 1
		local top = 0
		-- Your home: where, GO HOME, FURNISH, the door.
		if view and view.tier then
			top = 78
			local bar = Ui.new("Frame", { Name = "YourHome", BackgroundColor3 = Color3.fromHex("#1f3358"), Size = UDim2.new(1, 0, 0, 66), Parent = content }, {
				Ui.corner(16),
				Ui.gradient("#34507f", "#1f3358"),
				Ui.stroke(3, Ui.LINE),
			})
			local where = title(view.tier)
			local rentLeft = view.rent and view.rent.tier == view.tier and not view.owned[view.tier]
			Ui.text({ Name = "Where", Text = `🏠 {where}`, TextSize = 26, Stroke = 2.5, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(0.34, -16, 1, -16), TextScaled = true, Parent = bar })
			Ui.new("UITextSizeConstraint", { MaxTextSize = 26, Parent = bar:FindFirstChild("Where") })
			local tag = if rentLeft then left(view.rent.left) else "OWNED"
			Ui.text({ Name = "Left", Text = tag, TextSize = 18, Stroke = 2, TextColor3 = Color3.fromHex(if rentLeft then "#ffe082" else "#a5d6a7"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0.34, 0, 0, 0), Size = UDim2.new(0.18, 0, 1, 0), Parent = bar })
			local row = Ui.new("Frame", { Name = "Buttons", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.new(0.5, 0, 0, 48), Parent = bar }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			Ui.button({ Name = "Door", LayoutOrder = 1, Size = UDim2.new(0.38, -8, 1, 0), Parent = row }, "navy", function()
				if busy then
					return
				end
				busy = true
				local res, why = HomesPanel.ask("door", NEXT_DOOR[view.door] or "friends")
				busy = false
				if res then
					view = res
					render()
				elseif why then
					ctx.toast(why)
				end
			end, { text = DOOR[view.door] or DOOR.friends, textSize = 16, textStroke = 2 })
			Ui.button({ Name = "Furnish", LayoutOrder = 2, Size = UDim2.new(0.3, -8, 1, 0), Parent = row }, "green", function()
				ctx.close()
				local HomeFurnish = require(script.Parent.Parent:WaitForChild("HomeFurnish")) :: any
				task.spawn(HomeFurnish.go)
			end, { text = "🛋️ FURNISH", textSize = 18, textStroke = 2 })
			Ui.button({ Name = "GoHome", LayoutOrder = 3, Size = UDim2.new(0.32, -8, 1, 0), Parent = row }, "garage", function()
				ctx.close()
				local HomeFurnish = require(script.Parent.Parent:WaitForChild("HomeFurnish")) :: any
				task.spawn(HomeFurnish.goHome)
			end, { text = "🏠 GO HOME", textSize = 18, textStroke = 2 })
		end
		-- The homes, cheapest first (scrolling sideways); from a ring over a shop, only that flat.
		local street = type(arg) == "table" and type(arg.flat) == "string" and HomeStreet.find(arg.flat) or nil
		local tiers = if street then { street.tier } else Homes.ORDER
		if street then
			Ui.text({ Name = "Over", Text = `🏪 OVER {string.upper(street.shop.name)}`, TextSize = 24, Stroke = 2.5, Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 0, 34), Parent = content })
			top += 42
		end
		-- (Three across, and a slice of the fourth peeking in at the edge, so the row reads as one to
		-- scroll.)
		local cardW = math.max(270, ((content.AbsoluteSize.X > 0 and content.AbsoluteSize.X or 940) - 28) / (if #tiers > 3 then 3.25 else 3))
		local cards = Ui.new("ScrollingFrame", {
			Name = "Cards",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, top),
			Size = UDim2.new(1, 0, 1, -top),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.X,
			ScrollBarThickness = 8,
			ScrollBarImageColor3 = Color3.fromHex("#8fa6c8"),
			ScrollingDirection = Enum.ScrollingDirection.X,
			Parent = content,
		}, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = if #tiers <= 3 then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left, Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8) }),
		})
		-- Where each tier's flat would be and its prices: the ring's tower when opened from one, else
		-- where the server would put them (view.offers). Starter areas cost less (shared/Homes.AREAS).
		local here = type(arg) == "table" and type(arg.tower) == "number" and HomeView.tower(arg.tower) or street
		for i, id in tiers do
			local t = Homes.TIERS[id]
			local area = if here and (street or not t.street) then here.area elseif view and view.offers and view.offers[id] then view.offers[id].area else nil
			local rentPrice, buyPrice = Homes.priceOf(id, area)
			local card = Ui.new("Frame", { Name = id, LayoutOrder = i, BackgroundColor3 = Ui.WHITE, Size = UDim2.new(0, cardW, 1, -8), Parent = cards }, {
				Ui.corner(18),
				Ui.stroke(3, Ui.LINE),
				Ui.new("UISizeConstraint", { MinSize = Vector2.new(280, 0) }),
			})
			-- Its picture: the flat itself, furnished, cut open.
			local pic = Ui.new("Frame", { Name = "PictureHolder", BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.new(1, 0, 0.46, 0), Parent = card }, { Ui.corner(16) })
			local vp = HomePics.flat(pic, id)
			Ui.corner(16).Parent = vp
			Ui.new("Frame", { Name = "Fade", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0.5, 0), Position = UDim2.fromScale(0, 0.5), Parent = pic }, {
				Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.35) }) }),
			})
			local lvl = Ui.new("Frame", { Name = "Level", BackgroundColor3 = Color3.fromHex("#1f2a3d"), BackgroundTransparency = 0.1, Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(84, 30), Parent = pic }, { Ui.corner(12) })
			Ui.text({ Text = `LVL {t.level}`, TextSize = 20, Size = UDim2.fromScale(1, 1), Parent = lvl })
			if area and Homes.AREA_NAMES[area] then
				local where = Ui.new("Frame", { Name = "Area", BackgroundColor3 = Color3.fromHex("#1f2a3d"), BackgroundTransparency = 0.1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), Parent = pic }, {
					Ui.corner(12),
					Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
				})
				Ui.text({ Text = `📍 {Homes.AREA_NAMES[area]}`, TextSize = 18, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), Parent = where })
			end
			-- (Long names drawn smaller so they fit across the card: Luckiest Guy is about 0.6 of its size
			-- a letter.)
			local name = title(id)
			local size = math.floor(math.clamp((cardW - 20) / (utf8.len(name) or #name) / 0.6, 18, 30))
			Ui.text({ Name = "Title", Text = name, TextSize = size, Stroke = 3, Shadow = 3, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -16, 0, 40), Parent = pic })
			-- What it has.
			-- (Two rows of two, laid out by hand so they never run off the card.)
			local chips = Ui.new("Frame", { Name = "Chips", BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0.46, 10), Size = UDim2.new(1, -24, 0, CHIPS_H), Parent = card }, {
				Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			local chipRow: Frame? = nil
			for k, chip in CHIPS[id] do
				if k % 2 == 1 then
					chipRow = Ui.new("Frame", { Name = `Row{(k + 1) // 2}`, LayoutOrder = k, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28), Parent = chips }, {
						Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
					})
				end
				local c = Ui.new("Frame", { Name = `Chip{k}`, LayoutOrder = k, BackgroundColor3 = Color3.fromHex("#eef3fb"), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 28), Parent = chipRow }, {
					Ui.corner(10),
					Ui.stroke(2, Color3.fromHex("#c6d7ee")),
					Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
				})
				Ui.text({ Text = chip, Body = true, TextSize = 14, TextColor3 = Ui.INK, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 28), Parent = c })
			end
			-- Rent and buy.
			local buttons = Ui.new("Frame", { Name = "Buttons", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -12), Size = UDim2.new(1, -24, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = card }, {
				Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom }),
			})
			local owned = view and view.owned and view.owned[id]
			local living = view and view.tier == id
			local function act(op: string, a: any, b: any?)
				if busy then
					return
				end
				busy = true
				-- (Opened from a buy ring: the flat goes in that ring's tower, client/HomeRings.)
				local here = if street then street.id elseif type(arg) == "table" and type(arg.tower) == "number" and not t.street then arg.tower else nil
				if here and (op == "rent" or op == "buy" or op == "moveIn") then
					local ok, whyHere = HomesPanel.ask("here", a, here)
					if not ok then
						busy = false
						ctx.toast(whyHere or "Try again")
						return
					end
				end
				local res, why = HomesPanel.ask(op, a, b)
				busy = false
				if res then
					view = res
					render()
				elseif why then
					ctx.toast(why)
				end
			end
			if level < t.level then
				Ui.buy({ Name = "Locked", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 54), Parent = buttons }, `🔒 REACH LVL {t.level}`, "grey", nil, 22)
			elseif owned then
				if living then
					Ui.buy({ Name = "Yours", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 54), Parent = buttons }, "🏠 YOUR HOME", "green", function()
						ctx.close()
						local HomeFurnish = require(script.Parent.Parent:WaitForChild("HomeFurnish")) :: any
						task.spawn(HomeFurnish.goHome)
					end, 22)
				else
					Ui.buy({ Name = "MoveIn", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 54), Parent = buttons }, "🔑 MOVE IN", "garage", function()
						act("moveIn", id)
					end, 22)
				end
			else
				local renting = view and view.rent and view.rent.tier == id
				priceButton(buttons, 1, "garage", if renting then "+7 DAYS" else "RENT", `💰 {commas(rentPrice)}`, if renting then nil else "/ WEEK", function()
					act("rent", id)
				end)
				-- (Buying is a lot of coins: a second tap within a few seconds says yes.)
				local function buyButton(order: number, colours: string, with: string, price: string)
					local armed = 0
					local _, face = priceButton(buttons, order, colours, "BUY", price, nil, function() end)
					local label = face:FindFirstChild("Label") :: TextLabel
					Ui.onTap(face, function()
						if os.clock() - armed < 3 then
							act("buy", id, with)
							return
						end
						armed = os.clock()
						label.Text = "SURE?"
						task.delay(3, function()
							if label.Parent then
								label.Text = "BUY"
							end
						end)
					end)
				end
				buyButton(2, "green", "coins", `💰 {commas(buyPrice)}`)
				if t.gems then
					buyButton(3, "ten", "gems", `💎 {commas(t.gems)}`)
				end
			end
			-- Stacked up from the bottom: the buttons, the chips, and the picture takes what's
			-- left, so nothing meets however short the card is (a phone sideways).
			local nb = 0
			for _, b in buttons:GetChildren() do
				if b:IsA("GuiObject") then
					nb += 1
				end
			end
			local below = 12 + nb * BUTTON_H + math.max(0, nb - 1) * 8 + 10 + CHIPS_H
			chips.Position = UDim2.new(0, 12, 1, -below)
			pic.Size = UDim2.new(1, 0, 1, -(below + 10))
			if living and view.rent and view.rent.tier == id and not owned then
				local tag = Ui.new("Frame", { Name = "RentLeft", BackgroundColor3 = Color3.fromHex("#2e7d32"), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(130, 30), Parent = pic }, { Ui.corner(12) })
				Ui.text({ Text = left(view.rent.left), TextSize = 17, Size = UDim2.fromScale(1, 1), Parent = tag })
			end
		end
	end

	render()
	task.spawn(function()
		local res = HomesPanel.ask("state")
		if res and overlay.Parent then
			view = res
			render()
		end
	end)
	local _ = arg
	return overlay
end

return HomesPanel
