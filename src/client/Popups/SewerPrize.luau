--!strict
-- The prize card for the secret Side Quest under Meridian's square ("Down the Drain", shared/Sewer,
-- client/RatJoe): once Rat Joe is beaten and his vault reached, server/SideQuests pays and sets
-- "SideQuestNote" "<n>|sewer|finish|...". This card shows exactly what went in: the coins (600 +
-- 200 per level, Kegan's Side Quest pay), 15 gems and the "Sewer King" title.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local Quests = require(ReplicatedStorage.Shared:WaitForChild("SideQuests")) :: any
local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local Juice = require(script.Parent.Parent.Juice)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

local SewerPrize = {}

local W = 340
local H2 = Color3.fromHex("#e65100")

local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s
	repeat
		local k
		out, k = string.gsub(out, "^(%d+)(%d%d%d)", "%1,%2")
	until k == 0
	return out
end

-- One prize row: the item's own picture, then the amount in the display face, centred together.
local function row(card: Instance, kind: string, text: string, y: number)
	local w = 44 + 10 + Ui.textWidth(text, 30)
	local holder = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(w, 46), BackgroundTransparency = 1, Parent = card })
	local pic = Icons.picture(kind, holder, 44)
	pic.Position = UDim2.fromOffset(0, 1)
	Ui.text({ Text = text, TextSize = 30, TextColor3 = Ui.INK, Position = UDim2.fromOffset(54, 0), Size = UDim2.new(1, -54, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, Parent = holder })
end

local function show(ctx: any, level: number, done: () -> ())
	local q = Quests.byId.sewer
	local pay = Quests.reward(q, level)
	local h = 18 + 36 + 96 + 52 + 52 + 54 + 16 + 44 + 18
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
	Ui.text({ Name = "Title", Text = "Rat Joe beaten!", TextSize = 28, TextColor3 = H2, Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 32), Parent = face })
	y += 36
	-- Joe's crown off the cushion in his vault.
	local crown = Ui.text({ Name = "Crown", Text = "👑", TextSize = 80, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 92), Parent = face })
	y += 96
	row(face, "coin", `+{commas(pay.coins)}`, y)
	y += 52
	row(face, "bucks", `+{pay.bucks or 0}`, y)
	y += 52
	-- The title as it shows over the player's head.
	local tw = Ui.textWidth(`👑 {q.title}`, 24) + 36
	local pill = Ui.new("Frame", { Name = "Title", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(tw, 42), BackgroundColor3 = Color3.fromHex("#2e7d32"), Parent = face }, { Ui.corner(21), Ui.stroke(3, Kit.GOLD) })
	Ui.text({ Text = `👑 {q.title}`, TextSize = 24, Size = UDim2.fromScale(1, 1), Parent = pill })
	y += 54 + 16
	local function close()
		Kit.dismiss(overlay)
		done()
	end
	Kit.buttons(face, y, { { text = "Awesome!", go = close } })
	Sfx.win()
	task.delay(0.25, function()
		local at = Juice.centerOf(crown)
		if at then
			Juice.confetti(at, { count = 50, power = 1 })
			Juice.sparkles(at, { count = 10, spread = 2.5 })
		end
	end)
end

function SewerPrize.start(ctx: any)
	local player = Players.LocalPlayer
	local seen = player:GetAttribute("SideQuestNote")
	player:GetAttributeChangedSignal("SideQuestNote"):Connect(function()
		local raw = player:GetAttribute("SideQuestNote")
		if raw == seen or type(raw) ~= "string" then
			return
		end
		seen = raw
		-- (Since its prize bundle, the sewer's prize shows on Popups/SecretPrize's card.)
		local q = Quests.byId.sewer
		if not string.match(raw, "^%d+|sewer|finish|") or (q and q.prize and q.prize.aura) then
			return
		end
		-- The level they were paid at (the pay went in just before this note).
		local level = tonumber(store.useGame.getState().level) or 1
		Kit.push(ctx, "sewerPrize", 0, function(done)
			show(ctx, level, done)
		end)
	end)
end

return SewerPrize
