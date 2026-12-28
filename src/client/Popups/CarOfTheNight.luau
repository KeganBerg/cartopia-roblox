--!strict
-- Car of the Night's cards (shared/CarOfTheNight; the turntable and the show: client/CarOfTheNight):
--   * the Car of the Night card (G at the turntable when you're not putting a car on show): how to
--     show yours, what tonight's winner gets, and tonight's cars on show with their 🔥 and a 🔥
--     button each (one a night, not your own car).
--   * the show-off prize the first time you show a car each night: a toast with the exact pay.
--   * the winner's card (Popups/Jackpot) at dawn, or when they're next in the game: their own car,
--     the CAR OF THE NIGHT title, the coins, gems and XP, and SHOWSTOPPER on the win that brings it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AD = require(Shared:WaitForChild("AfterDark")) :: any
local COTN = require(Shared:WaitForChild("CarOfTheNight")) :: any
local Game = Shared:WaitForChild("Game")
local Ui = require(script.Parent.Parent.Ui) :: any
local Motion = require(script.Parent.Parent.Motion) :: any
local Juice = require(script.Parent.Parent.Juice) :: any
local RaceLock = require(script.Parent.Parent.RaceLock) :: any
local Picking = require(script.Parent.Parent.Picking) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local Thumb = require(script.Parent.Parent.Thumb) :: any
local RewardPic = require(script.Parent.Parent.RewardPic) :: any
local Kit = require(script.Parent.Kit) :: any
local Jackpot = require(script.Parent.Jackpot) :: any

local Popup = {}

Popup.W = 480
Popup.ROW = 66
Popup.ROWS = 3 -- rows seen at once (more scroll; four was too tall on a phone)

local INK = Color3.fromHex("#10131c")
local PINK = Color3.fromHex(AD.PINK)
local CYAN = Color3.fromHex(AD.CYAN)
local player = Players.LocalPlayer

local function show(): any
	return require(script.Parent.Parent.CarOfTheNight) :: any
end

-- The XP tile's own picture (as the taxi's, the heist's and the police chase's cards).
local function xpTile(value: number): any
	return {
		pic = "xp",
		value = value,
		colors = { "#b48bff", "#7a4cf0", "#4b2aa0" },
		draw = function(face: Frame, size: number, at: UDim2): RBXScriptConnection?
			Ui.text({ Text = "XP", TextSize = math.floor(size * 0.7), Stroke = 3, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), ZIndex = 5, Parent = face })
			return nil
		end,
	}
end

local function carName(model: string?): string
	local name = "Your car"
	pcall(function()
		local def = model and (require(Game:WaitForChild("data")) :: any).carDef(model)
		if def and def.name then
			name = def.name
		end
	end)
	return name
end

-- What the winner's card shows (the previews use it too): their own car on a pale stage, then the
-- title, the coins, the gems and the XP (and SHOWSTOPPER when this win brings it).
function Popup.wonOf(e: any): (any, { any })
	local model = if type(e.model) == "string" then e.model else nil
	local color = if type(e.color) == "string" then e.color else "#d81b60"
	local hero = nil
	if model then
		hero = {
			name = carName(model),
			draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
				local cw, chh = math.min(w, 420), h - 8
				local panel = Ui.new("Frame", { Name = "CarCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(cw, chh), BackgroundColor3 = Ui.WHITE, ZIndex = 5, Parent = box }, {
					Ui.corner(22),
					Ui.gradient("#ffffff", "#f3e9f5"),
					Ui.stroke(4, PINK),
				})
				local vp = Thumb.new("Cars", model, UDim2.fromOffset(cw - 24, chh - 16), Color3.fromHex(color), nil, Thumb.centre)
				vp.AnchorPoint = Vector2.new(0.5, 0.5)
				vp.Position = UDim2.fromScale(0.5, 0.5)
				vp.ZIndex = 6
				vp.Parent = panel
				return nil
			end,
		}
	end
	local tiles: { any } = {
		{ pic = "title", emoji = "🏆", words = COTN.TITLE, weight = 1.8 },
		{ pic = "coin", value = tonumber(e.coins) or COTN.WIN.coins },
		{ pic = "bucks", value = tonumber(e.gems) or COTN.WIN.gems },
		xpTile(tonumber(e.xp) or COTN.WIN.xp),
	}
	if e.stopper then
		table.insert(tiles, 2, { pic = "title", emoji = "⭐", words = string.upper(COTN.SHOWSTOPPER), weight = 1.8 })
	end
	return hero, tiles
end

function Popup.won(ctx: any, e: any, done: () -> ())
	local hero, tiles = Popup.wonOf(e)
	return Jackpot.show(ctx, {
		head = "Car of the Night!",
		banner = Jackpot.BANNER.gold,
		hero = hero,
		gems = if hero then nil else COTN.WIN.gems,
		tiles = tiles,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

-- ---- The Car of the Night card ------------------------------------------------------------------

-- How to put a car on show, for this player's controls.
local function howTo(): string
	local pad, touch, keys = false, false, true
	pcall(function()
		pad, touch, keys = UserInputService.GamepadEnabled, UserInputService.TouchEnabled, UserInputService.KeyboardEnabled
	end)
	if pad and not keys then
		return "Stop on the turntable, press d-pad up"
	elseif touch and not keys then
		return "Stop on the turntable, tap Put on show"
	end
	return "Stop on the turntable, press G"
end

local card: Instance? = nil
local drawRows: (() -> ())? = nil

-- The card. board: tonight's (client/CarOfTheNight.board); voted: whose car got your 🔥.
function Popup.card(ctx: any, board: any?, voted: number?)
	if card and card.Parent then
		return
	end
	local overlay: Instance
	local function close()
		if Kit.closing(overlay) then
			return
		end
		Kit.dismiss(overlay)
		card = nil
		drawRows = nil
	end
	overlay = Kit.overlay(ctx, false, close)
	card = overlay
	-- (As tall as tonight's cars need, up to ROWS of them.)
	local n = #((board or show().board()).rows or {})
	local listH = (Popup.ROW + 6) * math.clamp(n, 1, Popup.ROWS) + 4
	local W, H = Popup.W, 214 + listH + 70
	local shadow, face = Ui.shadowed({ Name = "CarOfTheNight", ZIndex = 45, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), Parent = overlay }, { radius = 22, stroke = 3, drop = 6, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#2a1240", "#0b0f1c").Parent = face
	Ui.text({ Text = string.upper(COTN.NAME), TextSize = 40, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 46), TextColor3 = PINK, Stroke = 3, Shadow = 4, ZIndex = 46, Parent = face })
	Ui.text({ Text = howTo(), TextSize = 22, Body = true, Weight = "heavy", Position = UDim2.fromOffset(20, 64), Size = UDim2.new(1, -40, 0, 28), TextColor3 = Ui.WHITE, ZIndex = 46, Parent = face })
	-- What the winner gets at dawn.
	Ui.text({ Text = "MOST 🔥 AT DAWN WINS", TextSize = 20, Position = UDim2.fromOffset(0, 102), Size = UDim2.new(1, 0, 0, 24), TextColor3 = CYAN, Stroke = 1.5, ZIndex = 46, Parent = face })
	local row = Ui.new("Frame", { Position = UDim2.fromOffset(16, 130), Size = UDim2.new(1, -32, 0, 44), BackgroundTransparency = 1, ZIndex = 46, Parent = face })
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), Parent = row })
	local function pic(kind: string, emoji: string, value: string, order: number)
		local box = Ui.new("Frame", { Size = UDim2.fromOffset(38, 38), BackgroundTransparency = 1, LayoutOrder = order, Parent = row })
		RewardPic.draw(kind, emoji, box, 38, UDim2.fromScale(0.5, 0.5), 47)
		Ui.text({ Text = value, TextSize = 26, Size = UDim2.fromOffset(Ui.textWidth(value, 26) + 6, 40), TextColor3 = Ui.WHITE, Stroke = 2, LayoutOrder = order + 1, ZIndex = 47, Parent = row })
	end
	pic("coin", "💰", Ui.commas(COTN.WIN.coins), 1)
	pic("bucks", "💎", Ui.commas(COTN.WIN.gems), 3)
	local xp = `{COTN.WIN.xp} XP`
	Ui.text({ Text = xp, TextSize = 26, Size = UDim2.fromOffset(Ui.textWidth(xp, 26) + 6, 40), TextColor3 = Color3.fromHex("#c9a8ff"), Stroke = 2, LayoutOrder = 5, ZIndex = 47, Parent = row })
	Ui.text({ Text = "+ title", TextSize = 24, Size = UDim2.fromOffset(Ui.textWidth("+ title", 24) + 6, 40), TextColor3 = PINK, Stroke = 2, LayoutOrder = 6, ZIndex = 47, Parent = row })
	-- Tonight's cars.
	Ui.text({ Text = "TONIGHT", TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(22, 184), Size = UDim2.new(1, -44, 0, 24), TextColor3 = Color3.fromHex("#cfe0f0"), Stroke = 1.5, ZIndex = 46, Parent = face })
	local list = Ui.new("ScrollingFrame", { Name = "Cars", Position = UDim2.fromOffset(14, 210), Size = UDim2.new(1, -28, 0, listH), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 46, Parent = face })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	local myVote = voted
	local function draw()
		for _, k in list:GetChildren() do
			if k:IsA("GuiObject") then
				k:Destroy()
			end
		end
		local b = board or show().board()
		local rows = b.rows or {}
		if #rows == 0 then
			Ui.text({ Text = "No cars on show yet. Be the first!", TextSize = 22, Body = true, Weight = "heavy", Size = UDim2.new(1, 0, 0, Popup.ROW), TextColor3 = Color3.fromHex("#cfe0f0"), ZIndex = 47, Parent = list })
			return
		end
		local v = myVote or player:GetAttribute("CarOfNightVoted")
		for i, r in rows do
			local uid, name, model, color, fire = r[1], tostring(r[2] or "?"), r[3], r[4], tonumber(r[5]) or 0
			local line = Ui.new("Frame", { Name = `Row{i}`, LayoutOrder = i, Size = UDim2.new(1, -8, 0, Popup.ROW), BackgroundColor3 = Color3.fromHex("#17132a"), ZIndex = 47, Parent = list }, {
				Ui.corner(14),
				Ui.stroke(2, if i == 1 and fire > 0 then PINK else Color3.fromHex("#3a2f5a")),
			})
			if type(model) == "string" then
				local th = Thumb.new("Cars", model, UDim2.fromOffset(96, Popup.ROW - 8), Color3.fromHex(if type(color) == "string" then color else "#d81b60"))
				th.Position = UDim2.fromOffset(6, 4)
				th.ZIndex = 48
				th.Parent = line
			end
			-- (A long name a little smaller, and cut short if it still won't fit before the 🔥.)
			local room = Popup.W - 28 - 8 - 110 - 178
			local size = math.clamp(math.floor(22 * room / math.max(1, Ui.textWidth(name, 22))), 16, 22)
			if Ui.textWidth(name, size) > room then
				local cut = name
				while #cut > 3 and Ui.textWidth(cut .. "…", size) > room do
					cut = string.sub(cut, 1, #cut - 1)
				end
				name = cut .. "…"
			end
			Ui.text({ Text = name, TextSize = size, Body = true, Weight = "heavy", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(110, 0), Size = UDim2.new(1, -110 - 178, 1, 0), TextColor3 = Ui.WHITE, ZIndex = 48, Parent = line })
			Ui.text({ Text = `🔥 {fire}`, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -110, 0.5, 0), Size = UDim2.fromOffset(62, 40), TextColor3 = Color3.fromHex("#ffb020"), Stroke = 2, ZIndex = 48, Parent = line })
			local at = { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(96, 42), ZIndex = 48, Parent = line }
			if uid == player.UserId then
				Ui.text({ Text = "YOU", TextSize = 24, AnchorPoint = at.AnchorPoint, Position = at.Position, Size = at.Size, TextColor3 = CYAN, Stroke = 2, ZIndex = 48, Parent = line })
			elseif v == uid then
				Ui.text({ Text = "🔥 GIVEN", TextSize = 20, AnchorPoint = at.AnchorPoint, Position = at.Position, Size = at.Size, TextColor3 = Color3.fromHex("#ffb020"), Stroke = 2, ZIndex = 48, Parent = line })
			elseif type(v) ~= "number" then
				Ui.buy(at, "🔥", "green", function()
					show().send("vote", uid)
				end, 26)
			end
		end
	end
	drawRows = function()
		board = nil
		pcall(draw)
	end
	draw()
	Ui.buy({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(150, 44), ZIndex = 47, Parent = face }, "OK", "green", close, 22)
	Motion.pop(shadow)
	pcall(Sfx.notify)
	-- (The 🔥 counts change as others vote: the rows drawn again.)
	local conn
	conn = workspace:GetAttributeChangedSignal("CarOfNight"):Connect(function()
		if not overlay.Parent then
			conn:Disconnect()
			return
		end
		if drawRows then
			drawRows()
		end
	end)
	return overlay
end

-- ---- In the game ---------------------------------------------------------------------------------

function Popup.start(ctx: any)
	local s = show()
	local function free(): boolean
		local StoryTalk = require(script.Parent.Parent.StoryTalk) :: any
		return not StoryTalk.showing() and not Picking.active() and not Kit.menuOpen(ctx) and not RaceLock.active() and not s.active()
	end
	s.onCard = function()
		if not Kit.menuOpen(ctx) and not RaceLock.active() then
			Popup.card(ctx)
		end
	end
	s.onVoted = function(uid: number)
		pcall(Sfx.coin)
		local name = "their"
		for _, r in s.board().rows or {} do
			if r[1] == uid then
				name = `{r[2]}'s`
			end
		end
		s.toast(`🔥 given to {name} car!`)
		if drawRows then
			-- (Their attribute comes a moment after.)
			task.delay(0.3, function()
				if drawRows then
					drawRows()
				end
			end)
		end
	end
	s.onPaid = function(e: any)
		pcall(Sfx.coin)
		s.toast(`Show-off prize! 💰 {Ui.commas(tonumber(e.coins) or COTN.SHOW.coins)}  +{tonumber(e.xp) or COTN.SHOW.xp} XP`)
	end
	s.onWon = function(e: any)
		Kit.push(ctx, `carOfTheNight:{e.wins or 0}`, 7, function(done)
			Juice.celebrate(3)
			Popup.won(ctx, e, done)
		end, free)
	end
end

return Popup
