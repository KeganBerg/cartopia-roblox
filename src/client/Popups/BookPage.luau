--!strict
-- The Explorer's Book's moments (shared/ExplorerBook; server/ExplorerBook pays and sets the
-- player's "BookNote" attribute):
--   * a NEW PAGE card in the top-centre stack (client/RacewayHud.layout, "BookPageCard") for a
--     few seconds: the page's icon in its chapter's colours, its name and the exact coins it paid
--     (several at once, the first time someone joins with finds from before the book: "12 NEW
--     PAGES" and the total). Tap it to open the book.
--   * a prize card (Popups/Jackpot) for each chapter filled, and for the whole book: exactly what
--     it gave (the Wayfinder car, its aura, the title, coins, gems).
--   * B opens and closes the book (no HUD button of its own: Kegan, 2026-12-23).

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Notices = require(script.Parent.Parent.Notices) :: any

local Motion = require(script.Parent.Parent.Motion)
local RewardPic = require(script.Parent.Parent.RewardPic) :: any
local Juice = require(script.Parent.Parent.Juice)
local RaceLock = require(script.Parent.Parent.RaceLock) :: any
local RacewayHud = require(script.Parent.Parent.RacewayHud) :: any
local Picking = require(script.Parent.Parent.Picking)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local Kit = require(script.Parent.Kit)
local Jackpot = require(script.Parent.Jackpot)
local SecretPrize = require(script.Parent.SecretPrize) :: any
local BookData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ExplorerBook")) :: any

local BookPage = {}

BookPage.CARD_W = 420
BookPage.CARD_H = 92
BookPage.SHOW_FOR = 5

local function lighten(hex: string, k: number): string
	local c = Color3.fromHex(hex)
	return Color3.new(c.R + (1 - c.R) * k, c.G + (1 - c.G) * k, c.B + (1 - c.B) * k):ToHex()
end
local function darken(hex: string, k: number): string
	local c = Color3.fromHex(hex)
	return Color3.new(c.R * (1 - k), c.G * (1 - k), c.B * (1 - k)):ToHex()
end

local card: Frame? = nil
local shown = 0

-- The NEW PAGE card: pages = new page ids (one or many), coins = what they paid.
function BookPage.card(root: Instance, ctx: any, pages: { string }, coins: number): Frame?
	if #pages == 0 then
		return nil
	end
	if card then
		card:Destroy()
		card = nil
	end
	shown += 1
	local mine = shown
	local first = BookData.get(pages[1])
	local ch = first and BookData.chapter(first.chapter)
	local color = if #pages == 1 and ch then ch.color else "#f0a400"
	local W, H = BookPage.CARD_W, BookPage.CARD_H
	local shadow, face = Ui.shadowed({ Name = "BookPageCard", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	-- The page's picture: its icon on its chapter's colours (a book for several pages).
	local tile = Ui.new("Frame", { Name = "Page", Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(H - 24, H - 24), BackgroundColor3 = Ui.WHITE, ZIndex = 21, Parent = face }, {
		Ui.corner(14),
		Ui.gradient(lighten(color, 0.3), darken(color, 0.2)),
		Ui.stroke(2.5, Ui.WHITE),
	})
	Ui.emojiIcon({ Text = if #pages == 1 and first then first.icon else "📖", TextSize = 40, Size = UDim2.fromScale(1, 1), ZIndex = 22, Parent = tile })
	local x = H - 2
	Ui.text({ Text = if #pages == 1 then "NEW PAGE!" else `{#pages} NEW PAGES!`, TextSize = 24, TextColor3 = Color3.fromHex("#ffd23f"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 10), Size = UDim2.new(1, -x - 12, 0, 30), Stroke = 2, Shadow = 3, ZIndex = 21, Parent = face })
	local nameL = Ui.text({ Text = if #pages == 1 and first then first.name else "Explorer's Book", TextSize = 20, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(x, 46), Size = UDim2.new(1, -x - 130, 0, 28), Stroke = 2, Shadow = 2, ZIndex = 21, Parent = face })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 14, Parent = nameL })
	if coins > 0 then
		-- The exact coins paid, at the right.
		local words = Ui.commas(coins)
		local w = 34 + 6 + Ui.textWidth(words, 22) + 4
		local chip = Ui.new("Frame", { Name = "Coins", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(w, 36), ZIndex = 22, Parent = face })
		RewardPic.draw("coin", "", chip, 32, UDim2.fromOffset(16, 18), 23)
		Ui.text({ Text = words, TextSize = 22, Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -38, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, Stroke = 2, Shadow = 2, ZIndex = 23, Parent = chip })
	end
	-- Tap it: open the book at that page's chapter.
	local hit = Ui.new("TextButton", { Name = "Open", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 25, Parent = face })
	Ui.onTap(hit, function()
		if ctx and ctx.open then
			ctx.open("book", if #pages == 1 and first then first.chapter else nil)
		end
	end)
	card = shadow
	RacewayHud.layout()
	Motion.pop(shadow)
	pcall(Sfx.unlock)
	Juice.sparkles(face, { count = 10 })
	task.delay(BookPage.SHOW_FOR, function()
		if shown == mine and card == shadow then
			card = nil
			-- (What's under it moves up once it's gone, never over it while it shrinks away.)
			shadow.Destroying:Once(function()
				task.defer(RacewayHud.layout)
			end)
			Motion.out(shadow)
		end
	end)
	return shadow
end

-- A chapter's or the whole book's prize card ("chapter:<id>" or "book").
function BookPage.prize(ctx: any, key: string, done: () -> ())
	if key == "book" then
		local b = BookData.BOOK
		return Jackpot.show(ctx, {
			head = "Book complete!",
			banner = Jackpot.BANNER.gold,
			cars = { b.car },
			tiles = {
				{
					pic = "aura",
					label = `{BookData.AURA_NAME} Aura`,
					colors = { "#7ff0e8", "#2aa59e", "#176a65" },
					weight = 1.6,
					draw = function(face: Frame, size: number, at: UDim2): RBXScriptConnection?
						local _o, conn = SecretPrize.orb(face, b.aura, size, at)
						return conn
					end,
				},
				{ pic = "title", words = b.title, weight = 1.8 },
				{ pic = "coin", value = b.coins },
				{ pic = "bucks", value = b.gems },
			},
			button = "Awesome!",
			sound = Sfx.win,
		}, done)
	end
	local id = string.match(key, "^chapter:(.+)$")
	local ch = id and BookData.chapter(id)
	if not ch or not ch.prize then
		done()
		return nil
	end
	local tiles: { any } = {}
	if ch.prize.title then
		table.insert(tiles, { pic = "title", words = ch.prize.title, weight = 1.8 })
	end
	table.insert(tiles, { pic = "coin", value = ch.prize.coins })
	return Jackpot.show(ctx, {
		head = `{ch.name} complete!`,
		banner = Jackpot.BANNER.gold,
		gems = ch.prize.gems,
		tiles = tiles,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

function BookPage.start(ctx: any)
	local player = Players.LocalPlayer
	local root = ctx.gui and ctx.gui:FindFirstChild("Root") or ctx.gui
	-- B: the book.
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or input.KeyCode ~= Enum.KeyCode.B or Picking.active() or RaceLock.active() or Kit.racing() then
			return
		end
		if ctx.panel and ctx.panel() == "book" then
			ctx.close()
		elseif not Kit.menuOpen(ctx) then
			ctx.open("book")
		end
	end)
	local seen: any = player:GetAttribute("BookNote")
	player:GetAttributeChangedSignal("BookNote"):Connect(function()
		local raw = player:GetAttribute("BookNote")
		if raw == seen or type(raw) ~= "string" then
			return
		end
		seen = raw
		local ok, note = pcall(HttpService.JSONDecode, HttpService, raw)
		if not ok or type(note) ~= "table" then
			return
		end
		local pages = if type(note.pages) == "table" then note.pages else {}
		if #pages > 0 and not Picking.active() then
			-- (Gold bonus pages' gems come on the card too: a bonus page is rare.)
			-- (Its turn in the main screen's one spot, after any race: client/Notices.)
			local coins = tonumber(note.coins) or 0
			Notices.card(`book:{raw}`, function()
				return BookPage.card(root, ctx, pages, coins)
			end, { rank = 1, again = true })
		end
		for i, key in (if type(note.prizes) == "table" then note.prizes else {}) do
			if type(key) == "string" then
				Kit.push(ctx, `bookPrize:{key}`, 6 + i * 0.01, function(done)
					Juice.celebrate(if key == "book" then 3 else 2)
					BookPage.prize(ctx, key, done)
				end, function()
					return not Picking.active() and not Kit.menuOpen(ctx) and not RaceLock.active()
				end)
			end
		end
	end)
end

return BookPage
