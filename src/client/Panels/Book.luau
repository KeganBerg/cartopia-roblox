--!strict
-- The Explorer's Book menu (pages and prizes in shared/ExplorerBook; the server keeps them,
-- server/ExplorerBook): one tab per chapter (Places, Secrets, Side Quests, Golden Keys, Rare
-- Finds) and a Prizes tab. Each page is a card: dark with a ❓ and its hint until it's found, then
-- in the chapter's colours with its picture, its name and the day it was found (a NEW tag on pages
-- found since the book was last read), and Go! where the Warp can take you back. Each chapter
-- shows its own prize over its pages; the Prizes tab shows every prize, the whole book's car and
-- aura included, exactly as they're given.
--
-- No HUD button of its own (Kegan, 2026-12-23: fewer HUD buttons): opened from the Warp menu's
-- Places section, the NEW PAGE card, and B (client/Popups/BookPage).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local RewardPic = require(script.Parent.Parent.RewardPic) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BookData = require(Shared:WaitForChild("ExplorerBook")) :: any

local Book = {}
Book.id = "book"

local me = Players.LocalPlayer

local GOLD = Color3.fromHex("#ffb300")
local GOLD_EDGE = Color3.fromHex("#b47a00")
local DARK_TOP, DARK_BOTTOM = "#2c3a5c", "#141c33"
local CARD_W, CARD_H = 214, 250
local PIC_H = 128
local GAP = 12
local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

-- Where the Warp can take you back to, for a found page: Warp.go's target, or nil.
local SECRET_WARP = { sewer = "sewer", gus = "sewer", icecave = "icecave", skyframe = "skyframe", rooftop = "rooftop", skyclimb = "rooftop", midnight = "tunnel", funland = "funland", cove = "cove", museum = "museum", bunker = "bunker", depths = "depths", manor = "manor", cometvault = "cometvault", stoneserpent = "stoneserpent", clifflab = "clifflab", fathom = "fathom", blackgull = "blackgull", canarydeep = "canarydeep", nightmuseum = "nightmuseum" }
local function warpTo(p: any): (string?, string?)
	local kind, key = p.how.kind, p.how.key
	if kind == "place" then
		if key == "raceway" then
			return "raceway", p.name
		end
		local okP, Places = pcall(require, Shared:WaitForChild("Places"))
		if okP and Places.spot(key) then
			return `place:{key}`, p.name
		end
	elseif kind == "quest" and p.chapter == "secrets" and SECRET_WARP[key] then
		return `secret:{SECRET_WARP[key]}`, p.name
	end
	return nil, nil
end

local function lighten(hex: string, k: number): string
	local c = Color3.fromHex(hex)
	return Color3.new(c.R + (1 - c.R) * k, c.G + (1 - c.G) * k, c.B + (1 - c.B) * k):ToHex()
end
local function darken(hex: string, k: number): string
	local c = Color3.fromHex(hex)
	return Color3.new(c.R * (1 - k), c.G * (1 - k), c.B * (1 - k)):ToHex()
end

local function dayText(at: number): string
	local t = os.date("*t", at) :: any
	return `Found {MONTHS[t.month]} {t.day}`
end

-- A prize chip: the game's own picture of coins or gems and the amount, as one group.
local function rewardChip(parent: Instance, kind: string, amount: number, order: number, size: number?)
	local s = size or 22
	local words = Ui.commas(amount)
	local w = s + 6 + Ui.textWidth(words, s) + 4
	local chip = Ui.new("Frame", { Name = `Reward{kind}`, BackgroundTransparency = 1, Size = UDim2.fromOffset(w, s + 8), LayoutOrder = order, Parent = parent })
	RewardPic.draw(kind, "", chip, s + 6, UDim2.fromOffset((s + 6) / 2, (s + 8) / 2), 3)
	Ui.text({ Text = words, TextSize = s, Position = UDim2.fromOffset(s + 8, 0), Size = UDim2.new(1, -(s + 8), 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Ui.INK, Parent = chip })
	return chip
end

-- A title as a gold pill.
local function titlePill(parent: Instance, title: string, order: number, size: number?)
	local s = size or 18
	local w = Ui.textWidth(title, s) + 28
	local pill = Ui.new("Frame", { Name = "Title", Size = UDim2.fromOffset(w, s + 12), BackgroundColor3 = Color3.fromHex("#ffd23f"), LayoutOrder = order, Parent = parent }, { Ui.round(), Ui.stroke(2.5, GOLD_EDGE) })
	Ui.text({ Text = title, TextSize = s, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.INK, Parent = pill })
	return pill
end

-- One horizontal centred row of chips.
local function chipRow(parent: Instance, props: { [string]: any }, padding: number?): Frame
	local align = props.Align or Enum.HorizontalAlignment.Center
	local frameProps = table.clone(props)
	frameProps.Align = nil
	local row = Ui.new("Frame", frameProps)
	row.BackgroundTransparency = 1
	row.Parent = parent
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = align, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, padding or 16), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
	return row
end

-- A fish (shared/FishModels) in a ViewportFrame filling `parent`, head to the left; `shadow`: drawn
-- as a dark silhouette (not caught yet).
local function fishPicture(parent: Instance, fishId: string, shadow: boolean?)
	local FishModels = require(Shared:WaitForChild("FishModels")) :: any
	local Fishing = require(Shared:WaitForChild("Fishing")) :: any
	local f = Fishing.fish(fishId)
	local vp = Ui.new("ViewportFrame", { Name = "Fish", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromHex("#c8d4e0"), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-0.4, -1, -0.6), Parent = parent })
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local len = if f then f.look.len else 3
	local model = FishModels.fish(fishId, CFrame.Angles(0, math.pi / 2, 0), world, 3 / len)
	if shadow then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = Color3.fromHex("#0d1426")
				d.Material = Enum.Material.SmoothPlastic
				d.Transparency = if d.Transparency > 0 then 1 else 0
			elseif d:IsA("Light") then
				d.Enabled = false
			end
		end
	end
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.4, 7.4), Vector3.new(0, 0, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	return vp
end

-- A page's card.
local function pageCard(parent: Instance, p: any, order: number, at: number?, seen: number, onGo: (string, string) -> ())
	local ch = BookData.chapter(p.chapter)
	local color = if ch then ch.color else "#2f8bff"
	local found = at ~= nil
	local edge = if p.bonus then GOLD_EDGE elseif found then Color3.fromHex(darken(color, 0.35)) else Ui.EDGE
	local card = Ui.new("Frame", { Name = p.id, LayoutOrder = order, BackgroundColor3 = Ui.WHITE, Parent = parent }, {
		Ui.corner(16),
		Ui.stroke(3, edge),
	})
	-- The picture: the chapter's colours and the page's icon once found, dark with a ❓ till then.
	local pic = Ui.new("Frame", { Name = "Picture", Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, PIC_H), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, Parent = card }, {
		Ui.corner(12),
		if found then Ui.gradient(lighten(color, 0.35), darken(color, 0.25)) else Ui.gradient(DARK_TOP, DARK_BOTTOM),
	})
	if found then
		-- A soft glow behind the icon.
		Ui.new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(96, 96), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.72, Parent = pic }, { Ui.round() })
		if p.fish then
			-- A Fish Book page: the fish itself, turned side-on.
			fishPicture(pic, p.fish)
		else
			Ui.emojiIcon({ Name = "Icon", Text = p.icon, TextSize = 60, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(90, 90), Parent = pic })
		end
	elseif p.fish then
		-- Not caught yet: its dark shape.
		fishPicture(pic, p.fish, true)
	else
		Ui.text({ Name = "Icon", Text = "?", TextSize = 64, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(90, 90), TextColor3 = Color3.fromHex("#8fa3c7"), Parent = pic })
	end
	if found and at and at > seen then
		local tag = Ui.new("Frame", { Name = "New", Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(56, 26), BackgroundColor3 = Color3.fromHex("#ff3d57"), Parent = pic }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
		Ui.text({ Text = "NEW", TextSize = 16, Size = UDim2.fromScale(1, 1), Parent = tag })
	end
	if p.bonus then
		local words = Ui.commas(p.gems or 0)
		local w = 30 + Ui.textWidth(words, 16) + 12
		local tag = Ui.new("Frame", { Name = "Bonus", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(w, 28), BackgroundColor3 = GOLD, Parent = pic }, { Ui.round(), Ui.stroke(2, GOLD_EDGE) })
		RewardPic.draw("bucks", "", tag, 22, UDim2.fromOffset(17, 14), 3)
		Ui.text({ Text = words, TextSize = 16, Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -36, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Ui.INK, Parent = tag })
	end
	if found then
		local to, name = warpTo(p)
		if to then
			-- (Under the day it was found, clear of the picture.)
			Ui.buy({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.fromOffset(104, 38), Parent = card }, "Go!", "green", function()
				onGo(to :: string, name or p.name)
			end, 18)
		end
	end
	-- The name, and the day it was found or the hint.
	local nameL = Ui.text({ Name = "Name", Text = p.name, TextSize = 20, TextScaled = true, TextColor3 = if found then Ui.INK else Ui.MUTED, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(12, PIC_H + 14), Size = UDim2.new(1, -24, 0, 24), Parent = card })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 14, Parent = nameL })
	local lineL = Ui.text({
		Name = if found then "Found" else "Hint",
		Text = if found and at then dayText(at) else p.hint,
		Body = true,
		Weight = "heavy",
		TextSize = 15,
		TextScaled = true,
		TextWrapped = true,
		TextColor3 = if found then Color3.fromHex(darken(color, 0.3)) else Ui.INK,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(12, PIC_H + 42),
		Size = UDim2.new(1, -24, 0, if found then 20 else CARD_H - PIC_H - 50),
		Parent = card,
	})
	Ui.new("UITextSizeConstraint", { MaxTextSize = 15, MinTextSize = 12, Parent = lineL })
	return card
end

-- A chapter's prize strip over its pages: what filling it gives, ✔ once it's paid.
local function chapterStrip(parent: Instance, ch: any, got: number, total: number, order: number)
	local done = got >= total
	local strip = Ui.new("Frame", { Name = "ChapterPrize", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 64), BackgroundColor3 = if done then Color3.fromHex("#fff8e1") else Ui.WHITE, Parent = parent }, {
		Ui.corner(16),
		Ui.stroke(3, if done then GOLD else Ui.EDGE),
	})
	-- Count and bar on the left.
	Ui.text({ Text = `{got} / {total}`, TextSize = 26, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 6), Size = UDim2.fromOffset(120, 30), Parent = strip })
	local bar = Ui.new("Frame", { Name = "Bar", Position = UDim2.fromOffset(16, 40), Size = UDim2.fromOffset(120, 14), BackgroundColor3 = Color3.fromHex("#c9d6e6"), ClipsDescendants = true, Parent = strip }, { Ui.round() })
	Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(math.clamp(got / math.max(1, total), if got > 0 then 0.08 else 0, 1), 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = bar }, {
		Ui.round(),
		Ui.gradient(lighten(ch.color, 0.25), ch.color),
	}), 14)
	-- The prize on the right.
	local row = chipRow(strip, { Name = "Prize", Position = UDim2.fromOffset(150, 0), Size = UDim2.new(1, -166, 1, 0), Align = Enum.HorizontalAlignment.Right }, 14)
	-- (A chapter with no prize of its own, the Story's: just its count.)
	if done and ch.prize then
		local okL = Ui.text({ Text = "✔ Chapter prize claimed", TextSize = 20, TextColor3 = Color3.fromHex("#2e7d32"), Size = UDim2.fromOffset(Ui.textWidth("✔ Chapter prize claimed", 20) + 8, 30), LayoutOrder = 9, Parent = row })
		okL.TextXAlignment = Enum.TextXAlignment.Right
	end
	local pz = ch.prize
	if pz and not done then
		rewardChip(row, "coin", pz.coins, 1)
		if pz.gems > 0 then
			rewardChip(row, "bucks", pz.gems, 2)
		end
		if pz.title then
			titlePill(row, pz.title, 3, 16)
		end
	end
	return strip
end

-- The Prizes tab: every chapter's prize and the whole book's.
local function prizesTab(list: Instance, pages: { [string]: number })
	local got, total = BookData.total(pages)
	local doneAll = got >= total
	-- The whole book first: the Wayfinder car, its aura, the title, coins and gems.
	local b = BookData.BOOK
	local big = Ui.new("Frame", { Name = "BookPrize", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 236), BackgroundColor3 = Color3.fromHex("#fff8e1"), Parent = list }, {
		Ui.corner(18),
		Ui.stroke(4, GOLD),
		Ui.gradient("#fffaf0", "#ffe9b0"),
	})
	Ui.text({ Text = if doneAll then "📖 Book complete!" else "📖 Fill every page", TextSize = 26, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 10), Size = UDim2.new(0.5, -18, 0, 32), Parent = big })
	Ui.text({ Text = `{got} / {total}`, TextSize = 26, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 10), Size = UDim2.new(0.5, -18, 0, 32), Parent = big })
	-- The car on a soft stage, with its name and PI.
	local stage = Ui.new("Frame", { Name = "Car", Position = UDim2.fromOffset(14, 50), Size = UDim2.new(0.5, -20, 0, 172), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, Parent = big }, {
		Ui.corner(14),
		Ui.gradient("#e6fffd", "#9fe3de"),
		Ui.stroke(2.5, Color3.fromHex("#2a8a84")),
	})
	local okKit, Kit = pcall(require, script.Parent.Parent.Popups.Kit)
	if okKit then
		local okT, thumb = pcall(Kit.carThumb, b.car, UDim2.new(1, -16, 1, -40), "#1f6f6b")
		if okT and thumb then
			(thumb :: GuiObject).Position = UDim2.fromOffset(8, 4)
			;(thumb :: GuiObject).Parent = stage
		end
	end
	Ui.text({ Text = `{BookData.CAR_NAME}  PI 146`, TextSize = 20, TextColor3 = Ui.INK, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -16, 0, 26), Parent = stage })
	-- The aura's orb, the title and the money on the right.
	local right = Ui.new("Frame", { Name = "Rest", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 50), Size = UDim2.new(0.5, -20, 0, 172), Parent = big })
	local okSP, SecretPrize = pcall(require, script.Parent.Parent.Popups.SecretPrize)
	if okSP then
		pcall(SecretPrize.orb, right, b.aura, 70, UDim2.new(0, 45, 0, 40))
	end
	Ui.text({ Text = `{BookData.AURA_NAME} Aura`, TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(96, 14), Size = UDim2.new(1, -96, 0, 26), Parent = right })
	Ui.text({ Text = "x2 luck", Body = true, Weight = "heavy", TextSize = 17, TextColor3 = Color3.fromHex("#2a8a84"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(96, 42), Size = UDim2.new(1, -96, 0, 22), Parent = right })
	local t = chipRow(right, { Name = "Title", Position = UDim2.fromOffset(0, 86), Size = UDim2.new(1, 0, 0, 34), Align = Enum.HorizontalAlignment.Left })
	titlePill(t, b.title :: string, 1, 18)
	local money = chipRow(right, { Name = "Money", Position = UDim2.fromOffset(0, 130), Size = UDim2.new(1, 0, 0, 34), Align = Enum.HorizontalAlignment.Left }, 18)
	rewardChip(money, "coin", b.coins, 1)
	rewardChip(money, "bucks", b.gems, 2)
	if doneAll then
		local seal = Ui.new("Frame", { Name = "Claimed", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -12), Size = UDim2.fromOffset(150, 34), BackgroundColor3 = Color3.fromHex("#2fae35"), Parent = big }, { Ui.round(), Ui.stroke(2.5, Color3.fromHex("#1d6b22")) })
		Ui.text({ Text = "✔ Claimed", TextSize = 20, Size = UDim2.fromScale(1, 1), Parent = seal })
	end
	-- Then a card per chapter.
	for i, ch in BookData.CHAPTERS do
		if ch.prize then
			local g, tt = BookData.count(ch.id, pages)
			local done = g >= tt
			local card = Ui.new("Frame", { Name = ch.id, LayoutOrder = 1 + i, Size = UDim2.new(1, 0, 0, 92), BackgroundColor3 = if done then Color3.fromHex("#fff8e1") else Ui.WHITE, Parent = list }, {
				Ui.corner(16),
				Ui.stroke(3, if done then GOLD else Ui.EDGE),
			})
			local tile = Ui.new("Frame", { Position = UDim2.fromOffset(12, 14), Size = UDim2.fromOffset(64, 64), BackgroundColor3 = Ui.WHITE, Parent = card }, {
				Ui.corner(14),
				Ui.gradient(lighten(ch.color, 0.3), ch.color),
				Ui.stroke(2.5, Color3.fromHex(darken(ch.color, 0.35))),
			})
			Ui.emojiIcon({ Text = ch.icon, TextSize = 36, Size = UDim2.fromScale(1, 1), Parent = tile })
			Ui.text({ Text = ch.name, TextSize = 22, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(90, 12), Size = UDim2.new(0.4, -90, 0, 28), Parent = card })
			Ui.text({ Text = if done then "✔ Claimed" else `{g} / {tt}`, TextSize = 20, TextColor3 = if done then Color3.fromHex("#2e7d32") else Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(90, 48), Size = UDim2.new(0.4, -90, 0, 26), Parent = card })
			local row = chipRow(card, { Name = "Prize", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0.6, -14, 1, 0), Align = Enum.HorizontalAlignment.Right }, 14)
			rewardChip(row, "coin", ch.prize.coins, 1)
			if ch.prize.gems > 0 then
				rewardChip(row, "bucks", ch.prize.gems, 2)
			end
			if ch.prize.title then
				titlePill(row, ch.prize.title, 3, 16)
			end
		end
	end
	-- And what every page pays.
	local note = chipRow(list, { Name = "PerPage", LayoutOrder = 20, Size = UDim2.new(1, 0, 0, 40) }, 10)
	Ui.text({ Text = "Every new page", TextSize = 20, TextColor3 = Ui.INK, Size = UDim2.fromOffset(Ui.textWidth("Every new page", 20) + 6, 30), LayoutOrder = 1, Parent = note })
	rewardChip(note, "coin", BookData.PAGE_COINS, 2)
end

function Book.open(ctx: any, arg: any): Instance
	local pages = BookData.decode(me:GetAttribute("Book"))
	local seen = tonumber(me:GetAttribute("BookSeen")) or 0
	local tab = if type(arg) == "string" and (arg == "prizes" or BookData.chapter(arg)) then arg else BookData.CHAPTERS[1].id
	local got, total = BookData.total(pages)
	local overlay, _sheet, body = Ui.panel(ctx.gui, `📖 Explorer's Book  {got}/{total}`, { width = 1000, height = 720, onClose = ctx.close })
	pcall(Sfx.tab)
	-- Reading it: pages found up to now lose their NEW tag next time.
	task.spawn(function()
		local remotes = ReplicatedStorage:FindFirstChild("Cartopia")
		local r = remotes and remotes:FindFirstChild("ExplorerBook") :: RemoteEvent?
		if r then
			r:FireServer("read")
		end
	end)

	-- (Tabs straight in the body: on a phone they become the rail down the left, Ui.railTabs.)
	local content = body
	local items = {}
	for _, ch in BookData.CHAPTERS do
		local g, t = BookData.count(ch.id, pages)
		table.insert(items, { id = ch.id, label = `{ch.icon} {string.upper(ch.name)} {g}/{t}` })
	end
	table.insert(items, { id = "prizes", label = "🏆 PRIZES" })
	local list: ScrollingFrame? = nil
	local function onGo(to: string, name: string)
		local okW, Warp = pcall(require, script.Parent.Parent.Popups.Warp)
		if okW and Warp.go(to, name) then
			ctx.close()
		end
	end
	local function render()
		if list then
			list:Destroy()
		end
		local top = 62
		local l = Ui.scroller({ Name = "List", Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 1, -top), Parent = content })
		list = l
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 12), Parent = l })
		if tab == "prizes" then
			Ui.new("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = l })
			prizesTab(l, pages)
			return
		end
		local ch = BookData.chapter(tab)
		Ui.new("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = l })
		local g, t = BookData.count(tab, pages)
		chapterStrip(l, ch, g, t, 1)
		-- The pages, in a grid that fits as many across as the menu's width takes.
		local grid = Ui.new("Frame", { Name = "Pages", LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = l })
		local layout = Ui.new("UIGridLayout", { CellPadding = UDim2.fromOffset(GAP, GAP), CellSize = UDim2.fromOffset(CARD_W, CARD_H), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = grid })
		local function fit()
			-- Cards stretch to fill each row (never under 170 wide), so no ragged gap is left.
			local w = grid.AbsoluteSize.X
			local s = grid:FindFirstAncestorOfClass("ScreenGui")
			local scale = 1
			local root = s and s:FindFirstChild("Root")
			local us = root and root:FindFirstChildOfClass("UIScale")
			if us and us.Scale > 0 then
				scale = us.Scale
			end
			w /= scale
			if w <= 0 then
				return
			end
			local cols = math.max(2, math.floor((w + GAP) / (CARD_W + GAP)))
			local cw = math.max(170, math.floor((w - GAP * (cols - 1)) / cols))
			layout.CellSize = UDim2.fromOffset(cw, CARD_H)
		end
		grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		fit()
		for i, p in BookData.pagesOf(tab) do
			pageCard(grid, p, i, pages[p.id], seen, onGo)
		end
	end
	Ui.tabs(content, items, tab, function(id: string)
		if id ~= tab then
			tab = id
			pcall(Sfx.tab)
			render()
		end
	end, { size = UDim2.new(1, 0, 0, 52), textSize = 16 })
	render()
	return overlay
end

return Book
