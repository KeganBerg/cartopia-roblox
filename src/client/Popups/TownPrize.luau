--!strict
-- The prize card for last week's Top Towns (server/Ratings prizes, paid by init.server's
-- townPrize.pay): the server sets the player's "TownPrize" attribute
-- ("<n>|<place>|<json { car?, bucks, crates?, title }>") once it has paid, and this card shows
-- exactly what went in: the car itself (its real model, turning), the crates as the Crate Depot's
-- own crates, the gems, and the "Town of the Week" title for 1st. Confetti and the win sound, like
-- the sewer's prize card (Popups/SewerPrize).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local data = require(Game.data) :: any
local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Picking = require(script.Parent.Parent.Picking)
local Thumb = require(script.Parent.Parent.Thumb) :: any
local RewardPic = require(script.Parent.Parent.RewardPic) :: any
local Juice = require(script.Parent.Parent.Juice)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

local TownPrize = {}

local W = 360
local H2 = Color3.fromHex("#e65100")
local GEM = Color3.fromHex("#1e88e5")
local CRATE_NAME = { gold = "Gold Crate", diamond = "Diamond Crate" }

-- One prize row: the item's own picture, then the amount, centred together.
local function row(card: Instance, kind: string, text: string, color: Color3, y: number)
	local w = 48 + 10 + Ui.textWidth(text, 28)
	local holder = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(w, 48), BackgroundTransparency = 1, Parent = card })
	RewardPic.draw(kind, "📦", holder, 48, UDim2.fromOffset(24, 24), 2)
	Ui.text({ Text = text, TextSize = 28, TextColor3 = color, Position = UDim2.fromOffset(58, 0), Size = UDim2.new(1, -58, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, Parent = holder })
end

-- The prize card (place 0: taking part).
function TownPrize.show(ctx: any, place: number, got: any, done: () -> ())
	local def = got.car and data.carDef(got.car)
	local crates: { { id: string, n: number } } = {}
	for id, n in got.crates or {} do
		table.insert(crates, { id = id, n = n })
	end
	table.sort(crates, function(a, b)
		return a.id < b.id
	end)
	local h = 18 + 36 + 26 + (if def then 128 + 34 else 0) + #crates * 56 + 56 + (if got.title then 54 else 0) + 16 + 44 + 18
	local overlay = Kit.overlay(ctx, true)
	local card, face = Ui.shadowed({ Name = "Prize", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, h), ZIndex = 2, Parent = overlay }, {
		radius = 22,
		stroke = 4,
		drop = 0,
		dark = 0.25,
		color = Kit.PANEL,
		strokeColor = Kit.GOLD,
		class = "TextButton",
	})
	face.Selectable = false
	Kit.popIn(card)
	local y = 18
	local medal = if place == 1 then "🥇" elseif place == 2 then "🥈" elseif place == 3 then "🥉" else "🏆"
	Ui.text({ Name = "Title", Text = if place > 0 then `{medal} #{place} in Top Towns!` else "🏘️ Thanks for playing!", TextSize = 28, TextColor3 = H2, Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 32), Parent = face })
	y += 36
	Ui.text({ Name = "Sub", Text = "Your prize for last week", Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Ui.INK, Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 22), Parent = face })
	y += 26
	local burstAt: GuiObject = face
	if def then
		-- The car itself, its real model turning (the same picture as the Top Towns tab).
		local stage = Ui.new("Frame", { Name = "Car", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(W - 48, 124), BackgroundColor3 = Color3.fromHex("#ffe9b8"), Parent = face }, { Ui.corner(16), Ui.stroke(2.5, Kit.GOLD) })
		local ok, vp = pcall(function()
			return Thumb.car(got.car, UDim2.fromOffset(W - 60, 116), { color = (def.colors or { "#eceff1" })[1] })
		end)
		if ok and vp then
			vp.AnchorPoint = Vector2.new(0.5, 0.5)
			vp.Position = UDim2.fromScale(0.5, 0.5)
			vp.Parent = stage
		end
		burstAt = stage
		y += 128
		Ui.text({ Name = "CarName", Text = def.name, TextSize = 26, TextColor3 = Ui.INK, Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 30), TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })
		y += 34
	end
	for _, c in crates do
		local name = CRATE_NAME[c.id] or "Crate"
		row(face, `crate:{c.id}`, if c.n > 1 then `{c.n} {name}s` else name, Ui.INK, y)
		y += 56
	end
	row(face, "bucks", `+{Ui.commas(got.bucks or 0)}`, GEM, y)
	y += 56
	if got.title then
		local words = "👑 Town of the Week"
		local tw = Ui.textWidth(words, 22) + 36
		local pill = Ui.new("Frame", { Name = "TitlePill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(tw, 42), BackgroundColor3 = Color3.fromHex("#2e7d32"), Parent = face }, { Ui.corner(21), Ui.stroke(3, Kit.GOLD) })
		Ui.text({ Text = words, TextSize = 22, Size = UDim2.fromScale(1, 1), Parent = pill })
		y += 54
	end
	y += 16
	local function close()
		Kit.dismiss(overlay)
		done()
	end
	Kit.buttons(face, y, { { text = "Awesome!", go = close } })
	Sfx.win()
	task.delay(0.25, function()
		local at = Juice.centerOf(burstAt)
		if at then
			Juice.confetti(at, { count = 50, power = 1 })
			Juice.sparkles(at, { count = 10, spread = 2.5 })
		end
		if place == 1 then
			Juice.celebrate(2)
		end
	end)
end

function TownPrize.start(ctx: any)
	local player = Players.LocalPlayer
	local seen: any = nil
	local function check()
		local raw = player:GetAttribute("TownPrize")
		if raw == seen or type(raw) ~= "string" then
			return
		end
		seen = raw
		local place, json = string.match(raw, "^%d+|(%d+)|(.*)$")
		if not place or not json then
			return
		end
		local ok, got = pcall(HttpService.JSONDecode, HttpService, json)
		if not ok or type(got) ~= "table" then
			return
		end
		-- Ranked after the welcome-back cards (paid on join); never over the plot picker or a menu.
		Kit.push(ctx, "townPrize", 6, function(done)
			TownPrize.show(ctx, tonumber(place) or 0, got, done)
		end, function()
			return not Picking.active() and not Kit.menuOpen(ctx)
		end)
	end
	player:GetAttributeChangedSignal("TownPrize"):Connect(check)
	-- (Paid on join, maybe before this started.)
	check()
end

return TownPrize
