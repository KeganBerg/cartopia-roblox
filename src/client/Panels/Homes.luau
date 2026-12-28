--!strict
-- The HOMES menu (at the HOMES desk in a home tower's lobby, client/HomeDesk, and the map's HOME
-- button): rent or buy a Shop Loft, City Apartment or Sky Penthouse (shared/Homes, Kegan's prices),
-- and for the home you have, GO HOME, FURNISH and who may come in.
-- arg: { furnish = true } opens straight on your home's bar (as from the map); { tower = key } from
-- a buy ring (client/HomeRings): renting or buying puts the flat in that tower; { visit = true }
-- on the VISIT tab (friends' homes in this server).

local Players = game:GetService("Players")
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
local VISIT_H = 84 -- a VISIT row

-- What each home has (Kegan, 2026-12-18: the old wrapping text pills looked "AI coded"): three
-- coloured icon tiles with a short bold word, and the furniture room as the fourth (option A).
local PERKS = {
	loft = { { "🏪", "SHOPS", "#ef6c4a" }, { "🛏️", "1 ROOM", "#42a5f5" }, { "🌤️", "BALCONY", "#26a69a" } },
	cafe = { { "☕", "CAFE", "#a1683a" }, { "🛏️", "1 ROOM", "#42a5f5" }, { "🌿", "PLANTS", "#43a047" } },
	market = { { "🧺", "MARKET", "#f9a825" }, { "🧱", "BRICK", "#c0502e" }, { "🔩", "STEEL", "#607d8b" } },
	neon = { { "🕹️", "ARCADE", "#7c4dff" }, { "💜", "NEON", "#d633f0" }, { "🛏️", "1 ROOM", "#42a5f5" } },
	apartment = { { "🏙️", "HIGH UP", "#5c6bc0" }, { "🛏️", "3 ROOMS", "#42a5f5" }, { "🌇", "BALCONY", "#ff7043" } },
	duplex = { { "👗", "BOUTIQUE", "#ec407a" }, { "🏢", "2 FLOORS", "#5c6bc0" }, { "🛏️", "LOFT BED", "#8d6e63" } },
	townhouse = { { "🏛️", "OLD TOWN", "#8d6e63" }, { "🏢", "3 FLOORS", "#5c6bc0" }, { "📚", "STUDY", "#43a047" } },
	penthouse = { { "👑", "TOP FLOOR", "#ffb300" }, { "🛁", "HOT TUB", "#26c6da" }, { "🌇", "TERRACE", "#ff7043" } },
	villa = { { "🏙️", "SKY HIGH", "#5c6bc0" }, { "🏊", "POOL", "#29b6f6" }, { "🌇", "TERRACE", "#ff7043" } },
	crown = { { "👑", "TALLEST", "#ffb300" }, { "🚗", "CAR LIFT", "#ef5350" }, { "🚁", "HELIPAD", "#66bb6a" } },
}
-- Tile rows: the icon tile and its word under it.
local TILE_H = 46
local CHIPS_H = TILE_H + 20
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
local function priceButton(parent: Instance, order: number, width: number, colours: string, label: string, price: string, after: string?, onClick: () -> ()): (Frame, TextButton)
	local shadow, face = Ui.button({ Name = label, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 54), Parent = parent }, colours, onClick, { radius = 14, drop = 4 })
	-- (Eight homes share the row now, so the cards are narrower: the price gets two thirds.)
	Ui.text({ Name = "Label", Text = label, TextSize = if #label > 5 then 19 else 24, Stroke = 2.5, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.34, -14, 1, 0), Parent = face })
	local holder = Ui.new("Frame", { Name = "Price", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0.66, -8, 1, 0), Parent = face }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	-- (A long price, as a top home's rent, drawn smaller rather than running into the word.)
	local room = width * 0.66 - 8
	local need = Ui.textWidth(price, 24) + (if after then 4 + Ui.textWidth(after, 15) else 0)
	local k = math.min(1, room / math.max(1, need))
	Ui.text({ Name = "Amount", Text = price, TextSize = math.max(16, math.floor(24 * k)), Stroke = 2.5, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), LayoutOrder = 1, Parent = holder })
	if after then
		Ui.text({ Name = "After", Text = after, TextSize = math.max(11, math.floor(15 * k)), Stroke = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), LayoutOrder = 2, Parent = holder })
	end
	return shadow, face
end

-- On a short screen (a phone on its side) the price buttons stand side by side, the word over the
-- price, so the card keeps room for its picture.
local function priceTile(parent: Instance, order: number, n: number, width: number, colours: string, label: string, price: string, onClick: () -> ()): (Frame, TextButton)
	local shadow, face = Ui.button({ Name = label, LayoutOrder = order, Size = UDim2.new(1 / n, -6, 1, 0), Parent = parent }, colours, onClick, { radius = 12, drop = 4 })
	-- (Sizes worked out from the button's width, so long prices shrink instead of running off.)
	local room = (width - 8 * (n - 1)) / n - 10
	local function fit(text: string, most: number): number
		return math.clamp(math.floor(most * room / math.max(1, Ui.textWidth(text, most))), 11, most)
	end
	-- (The word and the price as one block, centred up and down in the face with even room over
	-- and under: the word sat jammed against the top edge, Kegan's "audit alignment". Luckiest Guy
	-- draws high in its line box, so the block sits 3 lower to look centred.)
	local a, b = fit(label, 17), fit(price, 19)
	local stack = Ui.new("Frame", { Name = "Stack", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 3), Size = UDim2.fromScale(1, 1), Parent = face }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Ui.text({ Name = "Label", Text = label, TextSize = a, FontFace = Ui.displayFont(99), Stroke = 2, LayoutOrder = 1, Size = UDim2.new(1, -6, 0, a + 1), Parent = stack })
	Ui.text({ Name = "Amount", Text = price, TextSize = b, FontFace = Ui.displayFont(99), Stroke = 2, LayoutOrder = 2, Size = UDim2.new(1, -6, 0, b + 2), Parent = stack })
	return shadow, face
end

function HomesPanel.open(ctx: any, arg: any): Instance
	local overlay, _, body = Ui.panel(ctx.gui, "HOMES", { width = 980, height = 660, onClose = ctx.close })
	local view: any = nil
	local level = 1
	local busy = false
	local short = false

	local content = Ui.new("Frame", { Name = "Content", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = body })
	local tab = if type(arg) == "table" and arg.visit then "visit" else "homes"
	local visits: { any }? = nil -- (friends' homes here, nil while still asking who's a friend)
	local asking = false
	local render: () -> ()

	-- VISIT: every Roblox friend in this server with a home (client/HomeView's residents), their
	-- picture, name and home, and VISIT (in, if their door's open to you) or KNOCK (to their door).
	local function visitList(top: number)
		if not visits then
			Ui.text({ Name = "Looking", Text = "👋 Finding your friends' homes...", TextSize = 24, Stroke = 2, Position = UDim2.fromOffset(0, top + 40), Size = UDim2.new(1, 0, 0, 40), Parent = content })
			if not asking then
				asking = true
				task.spawn(function()
					local out = {}
					for _, r in HomeView.residents() do
						if r.userId ~= Players.LocalPlayer.UserId and r.userId > 0 and HomeView.friendOf(r.userId) then
							table.insert(out, r)
						end
					end
					table.sort(out, function(a: any, b: any)
						return string.lower(a.name) < string.lower(b.name)
					end)
					asking = false
					visits = out
					if overlay.Parent and tab == "visit" then
						render()
					end
				end)
			end
			return
		end
		local list = visits :: { any }
		if #list == 0 then
			Ui.text({ Name = "Nobody", Text = "👋 No friends with a home in this server yet", TextSize = 26, Stroke = 2.5, TextWrapped = true, Position = UDim2.new(0, 20, 0, top + 40), Size = UDim2.new(1, -40, 0, 70), Parent = content })
			Ui.buy({ Name = "Invite", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, top + 130), Size = UDim2.fromOffset(260, 54), Parent = content }, "👫 FRIENDS", "garage", function()
				ctx.open("friends")
			end, 22)
			return
		end
		local rows = Ui.new("ScrollingFrame", {
			Name = "Visits",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(-4, top - 4),
			Size = UDim2.new(1, 4, 1, -top + 4),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 8,
			ScrollBarImageColor3 = Color3.fromHex("#8fa6c8"),
			ScrollingDirection = Enum.ScrollingDirection.Y,
			Parent = content,
		}, {
			Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8) }),
		})
		for i, r in list do
			local row = Ui.new("Frame", { Name = `Visit{i}`, LayoutOrder = i, BackgroundColor3 = Ui.WHITE, Size = UDim2.new(1, 0, 0, VISIT_H), Parent = rows }, {
				Ui.corner(16),
				Ui.stroke(3, Ui.EDGE),
			})
			local face = Ui.new("Frame", { Name = "Avatar", BackgroundColor3 = Color3.fromHex("#5c6bc0"), Position = UDim2.fromOffset(12, (VISIT_H - 60) / 2), Size = UDim2.fromOffset(60, 60), Parent = row }, {
				Ui.round(),
				Ui.text({ Text = string.upper(string.sub(r.name, 1, 1)), TextSize = 28, Size = UDim2.fromScale(1, 1) }),
			})
			Ui.new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = `rbxthumb://type=AvatarHeadShot&id={r.userId}&w=60&h=60`, Parent = face }, { Ui.round() })
			local may = HomeView.mayEnter(r)
			Ui.text({ Name = "Who", Text = r.name, TextSize = 24, FontFace = Ui.displayFont(99), TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(86, 12), Size = UDim2.new(1, -86 - 190, 0, 30), Parent = row })
			Ui.text({ Name = "Home", Text = `🏠 {title(r.tier)}`, TextSize = 18, Body = true, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(86, 46), Size = UDim2.new(1, -86 - 190, 0, 24), Parent = row })
			Ui.buy({ Name = "Go", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(170, 54), Parent = row }, if may then "VISIT" else "🚪 KNOCK", if may then "green" else "garage", function()
				ctx.close()
				local HomeFurnish = require(script.Parent.Parent:WaitForChild("HomeFurnish")) :: any
				task.spawn(HomeFurnish.visit, r)
			end, 22)
		end
	end

	function render()
		for _, c in content:GetChildren() do
			c:Destroy()
		end
		local s = store.useGame.getState()
		level = s.level or 1
		local top = 0
		-- (A phone on its side: buttons in one row.)
		local cam = workspace.CurrentCamera
		short = cam ~= nil and cam.ViewportSize.Y > 0 and cam.ViewportSize.Y < 560
		-- HOMES and VISIT (friends' homes in this server), unless opened on one flat.
		local focused = type(arg) == "table" and (type(arg.flat) == "string" or type(arg.towerFlat) == "string")
		if not focused then
			Ui.tabs(content, { { id = "homes", label = "🏠 HOMES" }, { id = "visit", label = "👋 VISIT" } }, tab, function(id: string)
				if id ~= tab then
					tab = id
					visits = nil
					render()
				end
			end, { size = UDim2.new(1, 0, 0, 52), textSize = 18 })
			top = 62
		end
		if tab == "visit" and not focused then
			visitList(top)
			return
		end
		-- Your home: where, GO HOME, FURNISH, the door.
		if view and view.tier then
			local bar = Ui.new("Frame", { Name = "YourHome", BackgroundColor3 = Color3.fromHex("#1f3358"), Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 0, if short then 58 else 66), Parent = content }, {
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
			top += if short then 66 else 78
		end
		-- The homes, cheapest first (scrolling sideways); from a ring over a shop, only that flat.
		local street = type(arg) == "table" and type(arg.flat) == "string" and HomeStreet.find(arg.flat) or nil
		-- (From a FOR RENT door in a hallway, client/HomeView: only that flat's tier too.)
		local doorAt = not street and type(arg) == "table" and type(arg.towerFlat) == "string" and string.match(arg.towerFlat, "^%-?%d+:([^:]+):(%w+)$") and arg.towerFlat or nil
		local doorOf = doorAt and HomeView.tierOf(doorAt)
		local tiers = if street then { street.tier } elseif doorOf and Homes.TIERS[doorOf] then { doorOf } else Homes.ORDER
		if street then
			Ui.text({ Name = "Over", Text = `🏪 OVER {string.upper(street.shop.name)}`, TextSize = 24, Stroke = 2.5, Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 0, 34), Parent = content })
			top += 42
		elseif doorOf and Homes.TIERS[doorOf] then
			local floor, slot = string.match(doorAt :: string, "^%-?%d+:([^:]+):(%w+)$")
			Ui.text({ Name = "Over", Text = `🚪 FLAT {floor}{slot}`, TextSize = 24, Stroke = 2.5, Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 0, 34), Parent = content })
			top += 42
		end
		-- (Three across, and a slice of the fourth peeking in at the edge, so the row reads as one to
		-- scroll.)
		-- (A phone on its side with a home of your own: its bar takes a strip off the cards, so what
		-- lies on their pictures is drawn smaller. The BUY title badge lay over the level and area tags
		-- there; phone play-through 2026-12-26.)
		local tight = short and view ~= nil and view.tier ~= nil
		local WIN_H = if tight then 22 else 26
		local TAG_H, TAG_Y = if tight then 24 else 30, if tight then 6 else 10
		local cardW = math.max(270, ((content.AbsoluteSize.X > 0 and content.AbsoluteSize.X or 940) - 28) / (if #tiers > 3 then 3.25 else 3))
		local cards = Ui.new("ScrollingFrame", {
			Name = "Cards",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			-- (Out past the cards by 4 on each side, padded back in: the list cuts at its frame, and
			-- the cards' outlines are drawn outside them.)
			Position = UDim2.fromOffset(-4, top - 4),
			Size = UDim2.new(1, 8, 1, -top + 4),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.X,
			ScrollBarThickness = 8,
			ScrollBarImageColor3 = Color3.fromHex("#8fa6c8"),
			ScrollingDirection = Enum.ScrollingDirection.X,
			Parent = content,
		}, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = if #tiers <= 3 then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left, Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8) }),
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
			-- (On a short card the picture is a wide strip: closer in, so the room fills it.)
			local vp = HomePics.flat(pic, id, if short then 0.72 else nil)
			Ui.corner(16).Parent = vp
			Ui.new("Frame", { Name = "Fade", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0.5, 0), Position = UDim2.fromScale(0, 0.5), Parent = pic }, {
				Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.35) }) }),
			})
			local lvl = Ui.new("Frame", { Name = "Level", BackgroundColor3 = Color3.fromHex("#1f2a3d"), BackgroundTransparency = 0.1, Position = UDim2.fromOffset(10, TAG_Y), Size = UDim2.fromOffset(if tight then 68 else 84, TAG_H), Parent = pic }, { Ui.corner(12) })
			Ui.text({ Text = `LVL {t.level}`, TextSize = if tight then 16 else 20, Size = UDim2.fromScale(1, 1), Parent = lvl })
			-- (The home you rent: its days left take the area's corner, so the two never meet.)
			local renting = view and view.tier == id and view.rent and view.rent.tier == id and not (view.owned and view.owned[id])
			if renting then
				local tag = Ui.new("Frame", { Name = "RentLeft", BackgroundColor3 = Color3.fromHex("#2e7d32"), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, TAG_Y), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, TAG_H), Parent = pic }, {
					Ui.corner(12),
					Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
				})
				Ui.text({ Text = `⏳ {left(view.rent.left)}`, TextSize = if tight then 15 else 17, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, TAG_H), Parent = tag })
			elseif area and Homes.AREA_NAMES[area] then
				local where = Ui.new("Frame", { Name = "Area", BackgroundColor3 = Color3.fromHex("#1f2a3d"), BackgroundTransparency = 0.1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, TAG_Y), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, TAG_H), Parent = pic }, {
					Ui.corner(12),
					Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
				})
				Ui.text({ Text = `📍 {Homes.AREA_NAMES[area]}`, TextSize = if tight then 15 else 18, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, TAG_H), Parent = where })
			end
			-- (Long names drawn smaller so they fit across the card: Luckiest Guy is about 0.6 of its size
			-- a letter.)
			local name = title(id)
			local size = math.floor(math.clamp((cardW - 20) / (utf8.len(name) or #name) / 0.6, 18, if tight then 24 else 30))
			Ui.text({ Name = "Title", Text = name, TextSize = size, Stroke = 3, Shadow = 3, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if tight then -3 else -8), Size = UDim2.new(1, -16, 0, if tight then 28 else 40), Parent = pic })
			-- What buying it wins besides the home: the title over your head, in the colours it shows
			-- there (server/Homes.title). Only while it would be new to you.
			local winTitle = t.title or Homes.TITLE
			local club = winTitle ~= Homes.TITLE
			local ownedAll = (view and view.owned) or {}
			local hasClub = ownedAll.penthouse or ownedAll.villa or ownedAll.crown
			if (club and not hasClub) or (not club and next(ownedAll) == nil) then
				local badge = Ui.new("Frame", { Name = "TitleWin", BackgroundColor3 = Color3.fromHex("#14202f"), BackgroundTransparency = 0.15, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if tight then -32 else -50), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, WIN_H), Parent = pic }, {
					Ui.corner(13),
					Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
					Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
				})
				Ui.text({ Name = "Buy", Text = "BUY", TextSize = if tight then 14 else 16, Stroke = 1.5, TextColor3 = Color3.fromHex("#ffd54f"), LayoutOrder = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, WIN_H), Parent = badge })
				Ui.text({ Name = "Win", Text = `{if club then "🏙️" else "🏠"} {string.upper(winTitle)} TITLE`, TextSize = if tight then 14 else 16, Stroke = 1.5, TextColor3 = Color3.fromHex(if club then "#b388ff" else "#80deea"), LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, WIN_H), Parent = badge })
			end
			-- What it has: four even tiles in one row, never wrapping.
			local chips = Ui.new("Frame", { Name = "Chips", BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0.46, 10), Size = UDim2.new(1, -24, 0, CHIPS_H), Parent = card }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			local perks = table.clone(PERKS[id] or {})
			table.insert(perks, { "📦", `{t.items or 0} ITEMS`, "#8d6e63" })
			-- (Every word in the row one size, the smallest any of them needs to fit its tile: "40 ITEMS"
			-- was drawn smaller than "SHOPS" beside it.)
			local room = (cardW - 24 - 8 * (#perks - 1)) / #perks
			local wordSize = 14
			for _, perk in perks do
				wordSize = math.min(wordSize, math.clamp(math.floor(16 * room / math.max(1, Ui.textWidth(perk[2], 16))), 10, 14))
			end
			for k, perk in perks do
				local cell = Ui.new("Frame", { Name = `Perk{k}`, LayoutOrder = k, BackgroundTransparency = 1, Size = UDim2.new(1 / #perks, -6, 1, 0), Parent = chips })
				local tile = Ui.new("Frame", { Name = "Tile", BackgroundColor3 = Color3.fromHex(perk[3]), Size = UDim2.new(1, 0, 0, TILE_H), Parent = cell }, {
					Ui.corner(12),
					Ui.new("UIGradient", { Rotation = 90, Color = Ui.seq("#ffffff", "#c8c8c8") }),
				})
				Ui.text({ Name = "Icon", Text = perk[1], TextSize = 26, Size = UDim2.fromScale(1, 1), Parent = tile })
				-- (Words drawn smaller where they'd run past their tile.)
				local size = wordSize
				Ui.text({ Name = "Word", Text = perk[2], TextSize = size, FontFace = Ui.displayFont(99), TextColor3 = Ui.INK, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 0, 0, 16), Parent = cell })
			end
			-- Rent and buy (side by side on a short screen).
			local buttons = Ui.new("Frame", { Name = "Buttons", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -12), Size = UDim2.new(1, -24, 0, if short then BUTTON_H else 0), AutomaticSize = if short then Enum.AutomaticSize.None else Enum.AutomaticSize.Y, Parent = card }, {
				Ui.new("UIListLayout", { FillDirection = if short then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom }),
			})
			local owned = view and view.owned and view.owned[id]
			local living = view and view.tier == id
			local function act(op: string, a: any, b: any?)
				if busy then
					return
				end
				busy = true
				-- (Opened from a buy ring: the flat goes in that ring's tower, client/HomeRings; from a
				-- FOR RENT door, client/HomeView: that very flat, for its own tier.)
				local doorFlat = type(arg) == "table" and type(arg.towerFlat) == "string" and string.match(arg.towerFlat, "^%-?%d+:[^:]+:%w+$") and arg.towerFlat or nil
				local doorTier = doorFlat and HomeView.tierOf(doorFlat)
				local here = if street then street.id elseif doorFlat and doorTier == id then doorFlat elseif type(arg) == "table" and type(arg.tower) == "number" and not t.street then arg.tower else nil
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
				local n = if t.gems then 3 else 2
				if short then
					priceTile(buttons, 1, n, cardW - 24, "garage", if renting then "+7 DAYS" else "RENT", `💰 {commas(rentPrice)}`, function()
						act("rent", id)
					end)
				else
					priceButton(buttons, 1, cardW - 24, "garage", if renting then "+7 DAYS" else "RENT", `💰 {commas(rentPrice)}`, if renting then nil else "/ WEEK", function()
						act("rent", id)
					end)
				end
				-- (Buying is a lot of coins: a second tap within a few seconds says yes.)
				local function buyButton(order: number, colours: string, with: string, price: string)
					local armed = 0
					local face: TextButton
					if short then
						_, face = priceTile(buttons, order, n, cardW - 24, colours, "BUY", price, function() end)
					else
						_, face = priceButton(buttons, order, cardW - 24, colours, "BUY", price, nil, function() end)
					end
					local label = face:FindFirstChild("Label", true) :: TextLabel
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
			if short then
				nb = 1
			end
			local below = 12 + nb * BUTTON_H + math.max(0, nb - 1) * 8 + 10 + CHIPS_H
			chips.Position = UDim2.new(0, 12, 1, -below)
			pic.Size = UDim2.new(1, 0, 1, -(below + 10))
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
