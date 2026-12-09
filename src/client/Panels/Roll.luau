--!strict
-- Lucky Roll (Roblox only; server/Rolls, odds in shared/RollOdds): a free car roll machine. Rolls
-- come with time played, luck potions from goals, level ups and lucky drops. Every car shows its
-- true base "1 in X" and what it is at the player's luck right now.
--
-- The 🎲 button in the HUD's top-right row opens it (with a badge of rolls waiting), and so does
-- the walk-up machine in the hub (its ProximityPrompt carries the "LuckyRoll" attribute). Big
-- pulls anywhere in the server show a shout-out banner at the top of the screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local Thumb = require(script.Parent.Parent.Thumb)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local Juice = require(script.Parent.Parent.Juice)
local RollOdds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RollOdds")) :: any
local HttpService = game:GetService("HttpService")
local Auras = require(script.Parent.Parent.Auras)
local Data = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("data")) :: any

local Roll = {}
Roll.id = "roll"
Roll.hudOrder = 2

local WHY = {
	["no rolls"] = "No rolls left. A new one comes every 30 seconds!",
	slow = "Wait for the reel to stop",
	busy = "Couldn't roll right now. Try again.",
	["not loaded"] = "Your rolls are still loading",
	none = "You don't have that potion",
	["slow down"] = "Wait a moment, then try again",
	["town not loaded"] = "Your town is still loading",
}

local DARK = Color3.fromHex("#141b3a")
local GOLD = Color3.fromHex("#ffc531")
local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")

local LUCK_NAMES = {
	level = "Level",
	lucky = "Lucky Potion",
	super = "Super Potion",
	mega = "Mega Potion",
	miracle = "Miracle",
	bonus = "Bonus roll",
	server = "Server luck",
	streak = "Roll streak",
	keys = "Golden Keys",
	keyMaster = "Key Master",
	friends = "Friends here",
	event = "Hub event",
	login = "Login streak",
	aura = "Aura",
}

local function tierById(id: string, kind: string?): any
	local tiers = RollOdds.tiersOf(kind or "cars")
	for _, t in tiers do
		if t.id == id then
			return t
		end
	end
	return tiers[#tiers]
end

local function carName(model: string): string
	local def = Data.carDef(model)
	return if def then def.name else model
end

-- A pull's name: a car's, a skin's (body or part) or an aura's.
local function itemName(kind: string?, id: string): string
	if kind == "skins" then
		local def = Data.skinDef(id) or Data.modSkinDef(id)
		return if def then def.name else id
	elseif kind == "auras" then
		return RollOdds.AURA_NAMES[id] or id
	end
	return carName(id)
end

-- A chance as "1 in X", or as a share when it's most rolls (the Glow aura, a Rare skin...).
local function chanceText(p: number): string
	if p >= 0.5 then
		return `{math.floor(p * 100 + 0.5)}%`
	end
	local x = RollOdds.oneIn(p)
	return if x == math.huge then "—" else `1 in {RollOdds.commas(x)}`
end

local KINDS = { { id = "cars", label = "🏎️ Cars" }, { id = "skins", label = "🎨 Skins" }, { id = "auras", label = "✨ Auras" } }
local WHAT = { cars = "car", skins = "skin", auras = "aura" }

-- 1.84 -> "x1.84", 2 -> "x2".
local function times(v: number): string
	local r = math.floor(v * 100 + 0.5) / 100
	if r == math.floor(r) then
		return `x{math.floor(r)}`
	end
	return "x" .. string.gsub(string.format("%.2f", r), "0$", "")
end

-- How long the reel spins and how hard the reveal hits, by tier (rarest first in TIERS).
local REVEAL: { [string]: any } = {
	common = { spin = 0.9, shake = 0, flash = false, sfx = 0, wheel = "common" },
	uncommon = { spin = 1.1, shake = 0, flash = false, sfx = 0, wheel = "uncommon" },
	rare = { spin = 1.5, shake = 3, flash = true, sfx = 1, wheel = "rare" },
	epic = { spin = 2.2, shake = 6, flash = true, sfx = 2, wheel = "epic" },
	legendary = { spin = 3, shake = 10, flash = true, sfx = 3, wheel = "legendary" },
	mythic = { spin = 3.6, shake = 14, flash = true, sfx = 3, wheel = "legendary", rainbow = true },
	celestial = { spin = 4.2, shake = 18, flash = true, sfx = 3, wheel = "legendary", rainbow = true },
	divine = { spin = 5, shake = 24, flash = true, sfx = 3, wheel = "legendary", rainbow = true },
}

-- A quick shake of the camera (added on top of whatever the game's camera did this frame).
local function shakeCamera(strength: number, seconds: number)
	if strength <= 0 then
		return
	end
	local name = "LuckyRollShake"
	local start = os.clock()
	pcall(RunService.UnbindFromRenderStep, RunService, name)
	pcall(RunService.BindToRenderStep, RunService, name, Enum.RenderPriority.Camera.Value + 1, function()
		local t = os.clock() - start
		local cam = workspace.CurrentCamera
		if t > seconds or not cam then
			RunService:UnbindFromRenderStep(name)
			return
		end
		local k = strength * 0.04 * (1 - t / seconds)
		cam.CFrame *= CFrame.Angles(math.rad((math.random() - 0.5) * k * 4), math.rad((math.random() - 0.5) * k * 4), 0) + Vector3.new((math.random() - 0.5) * k, (math.random() - 0.5) * k, 0)
	end :: any)
end

-- A colour flash over the whole screen.
local function flash(gui: Instance, color: Color3, strong: boolean)
	local f = Ui.new("Frame", { Name = "RollFlash", ZIndex = 60, Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BackgroundTransparency = if strong then 0.15 else 0.45, BorderSizePixel = 0, Parent = gui })
	local tw = TweenService:Create(f, TweenInfo.new(if strong then 0.9 else 0.5, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
	tw.Completed:Connect(function()
		f:Destroy()
	end)
	tw:Play()
end

local function rainbow(t: number): Color3
	return Color3.fromHSV((t * 0.6) % 1, 0.65, 1)
end

function Roll.open(ctx: any): Instance
	local overlay, sheet, body = Ui.panel(ctx.gui, "🎲 Lucky Roll", { width = 540, height = 700, onClose = ctx.close })
	local alive = true
	overlay.Destroying:Connect(function()
		alive = false
	end)
	local list = Ui.scroller({ Name = "List", Size = UDim2.fromScale(1, 1), Parent = body })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 12), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = list })

	local info: any = nil
	local rolling = false
	local auto = false
	-- What the machine rolls: "cars", "skins" or "auras" (each roll spends one from the same stash).
	local kind = "cars"
	local setKind: (string) -> ()
	local tabRow = Ui.new("Frame", { Name = "Kinds", LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Parent = list })
	Ui.tabs(tabRow, KINDS, kind, function(id: string)
		setKind(id)
	end, { size = UDim2.fromScale(1, 1) })

	-- ── The stage: the reel, then the car ───────────────────────────────────────────────────
	local stage = Ui.new("Frame", { Name = "Stage", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 236), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, Parent = list }, {
		Ui.corner(16),
		Ui.stroke(3, GOLD),
		Ui.gradient("#2a2f6e", "#0c1028"),
	})
	-- A soft round glow behind the car: rings of light, fainter outward.
	local glow = Ui.new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(300, 300), BackgroundTransparency = 1, Parent = stage })
	local rings: { Frame } = {}
	for i, k in { 1, 0.74, 0.5 } do
		table.insert(rings, Ui.new("Frame", { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(k, k), BackgroundColor3 = GOLD, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = i, Parent = glow }, { Ui.round() }))
	end
	local function setGlow(color: Color3?, on: boolean)
		for i, r in rings do
			r.BackgroundTransparency = if on then 0.9 - i * 0.12 else 1
			if color then
				r.BackgroundColor3 = color
			end
		end
	end
	local carHolder = Ui.new("Frame", { Name = "Car", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 32), Size = UDim2.fromOffset(240, 120), BackgroundTransparency = 1, Parent = stage })
	local tierLabel = Ui.text({ Name = "Tier", Text = "", TextSize = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.new(1, -20, 0, 24), Stroke = 1.5, StrokeColor = Ui.BLACK, Parent = stage })
	local nameLabel = Ui.text({ Name = "CarName", Text = "Press ROLL!", TextSize = 28, TextScaled = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 152), Size = UDim2.new(1, -24, 0, 34), Stroke = 2, StrokeColor = Ui.BLACK, Parent = stage })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 30, Parent = nameLabel })
	local oddsLabel = Ui.text({ Name = "Odds", Text = "Rare cars are 1 in thousands. Luck makes them closer.", Body = true, Weight = "heavy", TextSize = 16, TextWrapped = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 186), Size = UDim2.new(1, -24, 0, 22), TextColor3 = Color3.fromHex("#dfe7ff"), Parent = stage })
	local extraLabel = Ui.text({ Name = "Extra", Text = "", Body = true, TextSize = 14, TextWrapped = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 208), Size = UDim2.new(1, -24, 0, 22), TextColor3 = GOLD, Parent = stage })

	-- ── Rolls, luck and the buttons ─────────────────────────────────────────────────────────
	local bar = Ui.new("Frame", { Name = "Bar", LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 160), BackgroundColor3 = Ui.WHITE, Parent = list }, { Ui.corner(14), Ui.stroke(2, Ui.EDGE) })
	local rollsText = Ui.text({ Name = "Rolls", Text = "🎲 … rolls", TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(0.5, -14, 0, 24), Parent = bar })
	local nextText = Ui.text({ Name = "Next", Text = "", Body = true, TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 32), Size = UDim2.new(0.5, -14, 0, 18), Parent = bar })
	local luckChip = Ui.new("Frame", { Name = "Luck", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(150, 40), BackgroundColor3 = Color3.fromHex("#3cc85a"), Parent = bar }, { Ui.corner(12), Ui.stroke(2, Color3.fromHex("#1d6b22")) })
	local luckText = Ui.text({ Name = "Text", Text = "🍀 Luck x1", TextSize = 20, Size = UDim2.fromScale(1, 1), Stroke = 1.2, StrokeColor = Color3.fromHex("#0f2a12"), Parent = luckChip })
	local luckWhy = Ui.text({ Name = "Why", Text = "", Body = true, TextSize = 12, TextColor3 = Ui.MUTED, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(14, 54), Size = UDim2.new(1, -28, 0, 28), Parent = bar })

	-- The Lucky Meter: fills with each roll that isn't Epic or rarer; full = the next one is.
	local meter = Ui.new("Frame", { Name = "Meter", Position = UDim2.fromOffset(14, 84), Size = UDim2.new(1, -28, 0, 18), BackgroundColor3 = Color3.fromHex("#e6ecf7"), Parent = bar }, { Ui.corner(9), Ui.stroke(1.5, Ui.EDGE) })
	local meterFill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromHex("#a64dff"), Parent = meter }, { Ui.corner(9) })
	local meterText = Ui.text({ Name = "Text", Text = "", Body = true, Weight = "heavy", TextSize = 12, TextColor3 = Ui.WHITE, Stroke = 1.5, StrokeColor = Ui.INK, ZIndex = 2, Size = UDim2.fromScale(1, 1), Parent = meter })

	local doRoll: () -> ()
	local rollShadow, rollFace = Ui.button({ Name = "RollButton", Position = UDim2.fromOffset(12, 110), Size = UDim2.new(0.62, -22, 0, 42), Parent = bar }, "green", function()
		if not auto then
			task.spawn(doRoll)
		end
	end, { text = "ROLL", textSize = 22, textShadow = 1.5, radius = 12 })
	local _ = rollShadow
	local autoShadow, autoFace = Ui.button({ Name = "AutoButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 110), Size = UDim2.new(0.38, -8, 0, 42), Parent = bar }, "navy", nil, { text = "AUTO: OFF", textSize = 17, textShadow = 1.5, radius = 12 })
	local _2 = autoShadow
	local result = Ui.text({ Name = "Result", Text = "", Body = true, TextSize = 14, TextColor3 = RED, TextWrapped = true, LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, Parent = list })

	-- ── Your auras (Auras tab): wear one, see how many of each ─────────────────────────────
	local auraHead = Ui.text({ Text = "✨ Your auras", TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 24), Visible = false, Parent = list })
	local auraCard = Ui.new("Frame", { Name = "AuraList", LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Ui.WHITE, Visible = false, Parent = list }, {
		Ui.corner(14),
		Ui.stroke(2, Ui.EDGE),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }),
		Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local wear: (string?) -> ()
	local auraSeen = ""
	local function drawAuras()
		if not info then
			return
		end
		-- Redrawn only when what they own or wear changed (draw() runs every second).
		local key = (info.aura or "") .. "|" .. HttpService:JSONEncode(info.auras or {})
		if key == auraSeen then
			return
		end
		auraSeen = key
		for _, c in auraCard:GetChildren() do
			if c:IsA("Frame") or c:IsA("TextLabel") then
				c:Destroy()
			end
		end
		Ui.text({ Text = "The one you wear shows around you and behind your car, for everyone nearby, and adds its luck.", Body = true, TextSize = 12, TextColor3 = Ui.MUTED, TextWrapped = true, LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 30), Parent = auraCard })
		local tiers = RollOdds.tiersOf("auras")
		local n = 0
		for ti = #tiers, 1, -1 do
			local t = tiers[ti]
			for _, id in t.cars do
				n += 1
				local have = (info.auras or {})[id] or 0
				local look = Auras.LOOKS[id]
				local row = Ui.new("Frame", { Name = id, LayoutOrder = n, Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, Parent = auraCard })
				local dot = Ui.new("Frame", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(0, 3), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = if have > 0 then 0 else 0.6, Parent = row }, { Ui.round(), Ui.stroke(2, Color3.fromHex(t.color)) })
				if look then
					Ui.new("UIGradient", { Color = Auras.seq(look.colors), Rotation = 45, Parent = dot })
				end
				Ui.text({ Text = if have > 0 then "✨" else "🔒", TextSize = 18, Size = UDim2.fromScale(1, 1), Parent = dot })
				local name = itemName("auras", id)
				Ui.text({ Text = if have > 1 then `{name}  x{have}` else name, TextSize = 16, TextColor3 = if have > 0 then Ui.INK else Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(48, 2), Size = UDim2.new(1, -170, 0, 20), Parent = row })
				local luck = if (t.luck or 1) > 1 then `+{math.floor((t.luck - 1) * 100 + 0.5)}% luck · ` else ""
				Ui.text({ Text = `{t.name} · {luck}{chanceText(RollOdds.chances(1, "auras")[t.id].car)}`, Body = true, TextSize = 12, TextColor3 = Color3.fromHex(t.color):Lerp(Ui.INK, 0.4), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(48, 22), Size = UDim2.new(1, -170, 0, 16), Parent = row })
				if have > 0 then
					local on = info.aura == id
					Ui.buy({ Name = "Wear", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(112, 36), Parent = row }, if on then "Take off" else "Wear", if on then "navy" else "green", function()
						wear(if on then nil else id)
					end, 14)
				end
			end
		end
	end

	-- ── Potions ─────────────────────────────────────────────────────────────────────────────
	Ui.text({ Text = "Luck potions", TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 6, Size = UDim2.new(1, 0, 0, 24), Parent = list })
	local potionRow = Ui.new("Frame", { Name = "Potions", LayoutOrder = 7, Size = UDim2.new(1, 0, 0, 2 * 152 + 8), BackgroundTransparency = 1, Parent = list }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 0, 152), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local potionCards: { [string]: any } = {}
	local drink: (string) -> ()
	for i, p in RollOdds.POTIONS do
		local card = Ui.new("Frame", { Name = p.id, LayoutOrder = i, Size = UDim2.new(1 / 3, -6, 1, 0), BackgroundColor3 = Ui.WHITE, Parent = potionRow }, { Ui.corner(14), Ui.stroke(2.5, Color3.fromHex(p.color)) })
		Ui.text({ Text = p.icon, TextSize = 30, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 34), Parent = card })
		Ui.text({ Text = p.name, TextSize = 14, TextColor3 = Ui.INK, TextWrapped = true, Position = UDim2.fromOffset(4, 38), Size = UDim2.new(1, -8, 0, 32), Parent = card })
		local effect = if p.seconds then `{times(p.luck)} luck · {math.floor(p.seconds / 60)} min` else `{times(p.luck)} luck · next roll`
		Ui.text({ Text = effect, Body = true, TextSize = 12, TextColor3 = Ui.MUTED, Position = UDim2.fromOffset(4, 70), Size = UDim2.new(1, -8, 0, 16), Parent = card })
		local have = Ui.text({ Name = "Have", Text = "You have 0", Body = true, Weight = "heavy", TextSize = 13, TextColor3 = Color3.fromHex(p.color), Position = UDim2.fromOffset(4, 86), Size = UDim2.new(1, -8, 0, 16), Parent = card })
		local _s, face = Ui.buy({ Name = "Drink", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -16, 0, 34), Parent = card }, "Drink", "green", function()
			drink(p.id)
		end, 15)
		potionCards[p.id] = { have = have, face = face, shadow = _s }
	end
	Ui.text({
		Text = "🧪 Daily login, daily goal chests, 1 in 50 rolls · ⚗️ Weekly chests, every 5th level, 1 in 500 rolls · 🔮 Crew chests, 1 in 2,000 rolls · 🌟 Levels 10, 20, 30, 40, 1 in 5,000 rolls. More luck: roll streaks, Golden Keys, friends or crewmates here, hub events and playing days in a row.",
		Body = true,
		TextSize = 12,
		TextColor3 = Ui.MUTED,
		TextWrapped = true,
		LayoutOrder = 8,
		Size = UDim2.new(1, 0, 0, 50),
		Parent = list,
	})

	-- ── The odds table ─────────────────────────────────────────────────────────────────────
	Ui.text({ Text = "Odds (true numbers)", TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 9, Size = UDim2.new(1, 0, 0, 24), Parent = list })
	local oddsCard = Ui.new("Frame", { Name = "OddsTable", LayoutOrder = 10, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Ui.WHITE, Parent = list }, {
		Ui.corner(14),
		Ui.stroke(2, Ui.EDGE),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }),
		Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local oddsHead = Ui.text({ Text = "Each car: base odds  ·  your odds now", Body = true, TextSize = 12, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 14), Parent = oddsCard })
	local nowLabels: { [string]: TextLabel } = {}
	local oddsRows: { Instance } = {}
	-- The rows for what's being rolled, rarest first. The last tier shares what's left.
	local function drawOdds()
		for _, r in oddsRows do
			r:Destroy()
		end
		table.clear(oddsRows)
		table.clear(nowLabels)
		oddsHead.Text = `Each {WHAT[kind]}: base odds  ·  your odds now`
		for i, t in RollOdds.tiersOf(kind) do
			local row = Ui.new("Frame", { Name = t.id, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Parent = oddsCard })
			table.insert(oddsRows, row)
			Ui.new("Frame", { Size = UDim2.fromOffset(8, 40), BackgroundColor3 = Color3.fromHex(t.color), Parent = row }, { Ui.corner(4), Ui.stroke(1, Ui.LINE, 0.6) })
			Ui.text({ Text = t.name, TextSize = 17, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(0.45, 0, 0, 22), Parent = row })
			local names = {}
			for _, m in t.cars do
				table.insert(names, itemName(kind, m))
			end
			local line = table.concat(names, ", ")
			if kind == "auras" and (t.luck or 1) > 1 then
				line ..= `  ·  +{math.floor((t.luck - 1) * 100 + 0.5)}% luck`
			end
			Ui.text({ Text = line, Body = true, TextSize = 11, TextColor3 = Ui.MUTED, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 22), Size = UDim2.new(1, -16, 0, 16), Parent = row })
			Ui.text({ Text = chanceText(RollOdds.chances(1, kind)[t.id].car), Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -112, 0, 2), Size = UDim2.fromOffset(110, 18), Parent = row })
			nowLabels[t.id] = Ui.text({ Text = "", Body = true, Weight = "heavy", TextSize = 14, TextColor3 = GREEN, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 2), Size = UDim2.fromOffset(108, 18), Parent = row })
		end
	end
	drawOdds()

	local shinyNote = Ui.text({
		Text = "Any car can come shiny: ✨ Gold is 10x rarer, 💎 Diamond 100x, 🌌 Galaxy 1,000x (luck doesn't change these).",
		Body = true,
		TextSize = 12,
		TextColor3 = Ui.MUTED,
		TextWrapped = true,
		LayoutOrder = 99,
		Size = UDim2.new(1, 0, 0, 30),
		Parent = oddsCard,
	})

	-- ── This week's rarest pulls ────────────────────────────────────────────────────────────
	Ui.text({ Text = "🏆 Rarest pulls this week", TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 11, Size = UDim2.new(1, 0, 0, 24), Parent = list })
	local boardCard = Ui.new("Frame", { Name = "Board", LayoutOrder = 12, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Ui.WHITE, Parent = list }, {
		Ui.corner(14),
		Ui.stroke(2, Ui.EDGE),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }),
		Ui.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local bestText = Ui.text({ Name = "Best", Text = "", Body = true, TextSize = 13, TextColor3 = Ui.MUTED, LayoutOrder = 13, Size = UDim2.new(1, 0, 0, 18), Parent = list })

	local function drawBoard(rows: { any }?)
		for _, c in boardCard:GetChildren() do
			if c:IsA("TextLabel") or c:IsA("Frame") then
				c:Destroy()
			end
		end
		if not rows or #rows == 0 then
			Ui.text({ Text = "No Rare-or-better pulls yet this week. Be the first!", Body = true, TextSize = 14, TextColor3 = Ui.MUTED, Size = UDim2.new(1, 0, 0, 20), Parent = boardCard })
			return
		end
		for i, r in rows do
			local t = RollOdds.tierOf(r.model or "", r.kind or "cars")
			local row = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, Parent = boardCard })
			Ui.text({ Text = `{i}. {r.name}`, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = if r.me then Ui.BLUE else Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(0.34, 0, 1, 0), Parent = row })
			Ui.text({ Text = r.car, Body = true, TextSize = 13, TextColor3 = if t then Color3.fromHex(t.color):Lerp(Ui.INK, 0.35) else Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromScale(0.34, 0), Size = UDim2.new(0.38, 0, 1, 0), Parent = row })
			Ui.text({ Text = `1 in {RollOdds.short(r.x)}`, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.72, 0), Size = UDim2.new(0.28, 0, 1, 0), Parent = row })
		end
	end

	local function setResult(text: string?, good: boolean?)
		result.Visible = text ~= nil
		result.Text = text or ""
		result.TextColor3 = if good then GREEN else RED
	end

	-- Shows the stash, luck, potions and odds from the server's info.
	local function draw()
		if not info then
			return
		end
		Ui.setText(rollsText, `🎲 {info.rolls} roll{if info.rolls == 1 then "" else "s"}`)
		nextText.Text = if info.nextIn then `+1 in {math.max(0, math.ceil(info.nextIn))}s · max {info.max}` else `Full ({info.max})`
		local luck = info.luck
		Ui.setText(luckText, `🍀 Luck {times(luck.total)}`)
		local bits = {}
		for _, b in luck.bits do
			if b.luck ~= 1 then
				local name = LUCK_NAMES[b.id] or b.id
				local left = info.left and info.left[b.id]
				table.insert(bits, `{name} {times(b.luck)}{if left then ` ({Ui.clock(left)})` else ""}`)
			end
		end
		if luck.raw > luck.total then
			table.insert(bits, `max {times(luck.total)}`)
		end
		luckWhy.Text = "Luck: " .. (if #bits > 0 then table.concat(bits, " · ") else "level up and drink potions for more")
		local dry, pity = info.dry or 0, info.pity or 300
		meterFill.Size = UDim2.fromScale(math.clamp(dry / pity, 0, 1), 1)
		meterText.Text = if dry >= pity then "🔮 Lucky Meter full: your next roll is Epic or rarer!" else `🔮 Lucky Meter {dry}/{pity}: full = a guaranteed Epic`
		luckChip.BackgroundColor3 = if luck.total >= 10 then Color3.fromHex("#ffb300") elseif luck.total >= 2 then Color3.fromHex("#2f8bff") else Color3.fromHex("#3cc85a")
		local label = rollFace:FindFirstChild("Label") :: TextLabel?
		if label then
			Ui.setText(label, if info.bonusIn == 1 then "ROLL ✨ BONUS" else "ROLL")
		end
		for id, c in potionCards do
			local n = info.potions[id] or 0
			local left = info.left and info.left[id]
			c.have.Text = if left then `On: {Ui.clock(left)} · have {n}` elseif id == "miracle" and (info.miracle or 0) > 0 then `On: next roll · have {n}` else `You have {n}`
			c.shadow.Visible = n > 0
		end
		if kind ~= "cars" then
			meterText.Text = "🔮 Lucky Meter: fills with car rolls only"
		end
		drawAuras()
		local c = RollOdds.chances(luck.total, kind)
		for id, l in nowLabels do
			l.Text = chanceText(c[id].car)
		end
		bestText.Text = if info.best then `Your rarest pull ever: {carName(info.best.model)} (1 in {RollOdds.commas(info.best.x)})` else ""
	end

	local function refresh()
		local ok, got = Remote.social("rolls", nil, true)
		if not alive then
			return
		end
		if ok and type(got) == "table" then
			info = got
			draw()
			drawBoard(got.board)
		else
			setResult(WHY[got] or "Couldn't load your rolls. Try again in a moment.")
		end
	end

	-- The reel: names flick past, slowing down, then the car.
	local thumb: Instance? = nil
	local function reveal(got: any, quick: boolean)
		local what = got.kind or "cars"
		local tier = tierById(got.tier, what)
		local shiny = RollOdds.shiny(got.variant)
		local title = (if shiny then shiny.name .. " " else "") .. itemName(what, got.model)
		local fx = REVEAL[tier.id] or REVEAL.common
		-- A shiny pull hits at least as hard as an Epic.
		if shiny and (fx.shake or 0) < REVEAL.epic.shake then
			fx = REVEAL.epic
		end
		local spin = if quick and got.x < 2500 then 0.45 else fx.spin
		if thumb then
			thumb:Destroy()
			thumb = nil
		end
		setGlow(nil, false)
		extraLabel.Text = ""
		oddsLabel.Text = ""
		-- Names from every tier, rarest ones too, so the reel teases big pulls.
		local pool = {}
		for _, t in RollOdds.tiersOf(what) do
			for _, m in t.cars do
				table.insert(pool, { m, t })
			end
		end
		-- The lever (not on every Auto roll), and a riser under the last stretch before a big pull.
		if not quick then
			Sfx.roll.pull()
		end
		if tier.x >= 2500 or shiny then
			local rise = math.min(spin, 1.5)
			task.delay(spin - rise, Sfx.roll.riser, rise)
		end
		local start = os.clock()
		local nextAt = 0
		while alive and os.clock() - start < spin do
			local t = (os.clock() - start) / spin
			if os.clock() >= nextAt then
				local pick = pool[math.random(1, #pool)]
				nameLabel.Text = itemName(what, pick[1])
				tierLabel.Text = string.upper(pick[2].name)
				tierLabel.TextColor3 = Color3.fromHex(pick[2].color)
				nameLabel.TextColor3 = Ui.WHITE
				Sfx.roll.tick(1 - t)
				nextAt = os.clock() + 0.04 + t * t * 0.22
			end
			task.wait()
		end
		if not alive then
			return
		end
		-- The car.
		local color = Color3.fromHex(tier.color)
		tierLabel.Text = (if shiny then `{shiny.icon} {string.upper(shiny.name)} · ` else "") .. string.upper(tier.name) .. (if got.pity then " · LUCKY METER" elseif got.bonus then " · BONUS ROLL" else "")
		tierLabel.TextColor3 = if shiny then Color3.fromHex(shiny.color) else color
		nameLabel.Text = title
		nameLabel.TextColor3 = color
		if got.x < 2 then
			oddsLabel.Text = `{chanceText(RollOdds.chances(1, what)[tier.id].car)} of rolls`
		else
			oddsLabel.Text = `1 in {RollOdds.commas(got.x)}` .. (if got.luck > 1 then `  ·  with your {times(got.luck)} luck: 1 in {RollOdds.commas(got.now)}` else "")
		end
		local bits = {}
		if what == "auras" then
			if got.dupe then
				table.insert(bits, `You have {got.count or 2} of these`)
			else
				table.insert(bits, if info and info.aura == got.model then "NEW AURA! You're wearing it" else "NEW AURA! Wear it below")
			end
		elseif got.dupe then
			if got.coins then
				table.insert(bits, `Already yours: +{Ui.commas(got.coins)} coins`)
			elseif got.bucks then
				table.insert(bits, `Already yours: +{got.bucks} gems`)
			else
				table.insert(bits, "Already yours")
			end
		elseif what == "skins" then
			table.insert(bits, if Data.skinDef(got.model) then "NEW SKIN! Put it on any car in your garage" else "NEW PART SKIN! For spoilers, hoods, kits and exhausts")
		else
			table.insert(bits, "NEW CAR! It's in your garage")
		end
		if got.drop then
			local p = RollOdds.potion(got.drop)
			if p then
				table.insert(bits, `{p.icon} Found a {p.name}!`)
			end
		end
		extraLabel.Text = table.concat(bits, "  ·  ")
		local ok, vp
		if what == "auras" then
			-- An aura: a glowing orb in its colours.
			local look = Auras.LOOKS[got.model]
			ok, vp = true, Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(110, 110), BackgroundColor3 = Ui.WHITE }, {
				Ui.round(),
				Ui.stroke(4, color),
				Ui.new("UIGradient", { Color = Auras.seq(if look then look.colors else { "#ffffff" }), Rotation = 45 }),
				Ui.text({ Text = "✨", TextSize = 54, Size = UDim2.fromScale(1, 1) }),
			})
		elseif what == "skins" and Data.skinDef(got.model) then
			-- A body skin, shown on a car.
			ok, vp = pcall(Thumb.car, "speedster", UDim2.fromScale(1, 1), { color = "#e53935", finish = "gloss", stripe = nil } :: any, nil, nil, nil, nil, got.model, nil)
		elseif what == "skins" then
			-- A part skin: a badge in its tier's colour.
			ok, vp = true, Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(110, 110), BackgroundColor3 = color }, {
				Ui.round(),
				Ui.stroke(4, Ui.WHITE),
				Ui.text({ Text = "🎨", TextSize = 54, Size = UDim2.fromScale(1, 1) }),
			})
		else
			ok, vp = pcall(Thumb.car, got.model, UDim2.fromScale(1, 1), { color = got.color or "#e53935", finish = got.variant or "gloss", stripe = nil } :: any)
			if not ok then
				ok, vp = pcall(Thumb.new, "Cars", got.model, UDim2.fromScale(1, 1))
			end
		end
		if ok and vp then
			if vp:IsA("ViewportFrame") then
				vp.BackgroundTransparency = 1
			end
			vp.Parent = carHolder
			thumb = vp
		end
		if got.x >= 250 then
			setGlow(if shiny then Color3.fromHex(shiny.color) else color, true)
		end
		if fx.flash then
			flash(ctx.gui, if shiny then Color3.fromHex(shiny.color) else color, got.x >= 25000)
		end
		-- Paper for a new car or a rare pull, more the rarer it is (client/Juice).
		if got.x >= 250 then
			Juice.celebrate(if got.x >= 25000 then 3 elseif got.x >= 2500 then 2 else 1)
		elseif not got.dupe and not quick then
			Juice.confetti(nil, { count = 24, power = 0.7 })
		end
		if fx.shake > 0 then
			shakeCamera(fx.shake, 0.4 + fx.shake * 0.05)
			local home = sheet.Position
			task.spawn(function()
				for i = 1, 10 do
					if not alive then
						return
					end
					local k = fx.shake * (1 - i / 10)
					sheet.Position = home + UDim2.fromOffset((math.random() - 0.5) * k, (math.random() - 0.5) * k)
					task.wait(0.03)
				end
				sheet.Position = home
			end)
		end
		-- Each tier has its own sting, bigger the rarer (Sounds/Sfx roll-reveal-*); a shiny sparkles on top.
		Sfx.roll.reveal(tier.id)
		if shiny then
			task.delay(0.2, Sfx.roll.shiny)
		end
		if fx.rainbow or (shiny and shiny.id ~= "gold") then
			task.spawn(function()
				local t0 = os.clock()
				while alive and nameLabel.Text == title and os.clock() - t0 < 6 do
					local c = rainbow(os.clock() - t0)
					nameLabel.TextColor3 = c
					tierLabel.TextColor3 = c
					setGlow(c, true)
					task.wait()
				end
			end)
		end
		-- A rare pull holds the stage a moment, even on Auto.
		task.wait(if got.x >= 2500 then 2.2 elseif quick then 0.35 else 0.6)
	end

	doRoll = function()
		if rolling then
			return
		end
		rolling = true
		setResult(nil)
		local ok, got = Remote.social("roll", kind, true)
		if not alive then
			rolling = false
			return
		end
		if ok and type(got) == "table" then
			if got.info then
				info = got.info
				draw()
			end
			reveal(got, auto)
		else
			setResult(WHY[got] or "That didn't work. Try again.")
			auto = false
			local label = autoFace:FindFirstChild("Label") :: TextLabel?
			if label then
				Ui.setText(label, "AUTO: OFF")
			end
			task.wait(0.3)
		end
		rolling = false
	end

	wear = function(id: string?)
		local ok, got = Remote.social("wear", id, true)
		if not alive then
			return
		end
		if ok and type(got) == "table" then
			info = got
			draw()
			if id then
				Sfx.roll.aura()
			else
				Sfx.click()
			end
			setResult(if id then `✨ Wearing {itemName("auras", id)}` else "Aura taken off", true)
		else
			setResult(if got == "none" then "You don't have that aura yet" else WHY[got] or "That didn't work. Try again.")
		end
	end

	setKind = function(id: string)
		kind = id
		drawOdds()
		shinyNote.Visible = kind == "cars"
		auraHead.Visible = kind == "auras"
		auraCard.Visible = kind == "auras"
		oddsLabel.Text = if kind == "skins" then "21 skins: Rare, Epic and Legendary." elseif kind == "auras" then "Auras glow around you and add luck." else "Rare cars are 1 in thousands. Luck makes them closer."
		draw()
	end

	autoFace.Activated:Connect(function()
		auto = not auto
		local label = autoFace:FindFirstChild("Label") :: TextLabel?
		if label then
			Ui.setText(label, if auto then "AUTO: ON" else "AUTO: OFF")
		end
		if auto then
			task.spawn(function()
				while alive and auto do
					doRoll()
					task.wait(0.1)
				end
			end)
		end
	end)

	drink = function(id: string)
		local ok, got = Remote.social("drink", id, true)
		if not alive then
			return
		end
		if ok and type(got) == "table" then
			info = got
			draw()
			local p = RollOdds.potion(id)
			Sfx.roll.potion()
			setResult(`{p.icon} {p.name} on! Luck is now {times(got.luck.total)}.`, true)
		else
			setResult(WHY[got] or "That didn't work. Try again.")
		end
	end

	-- Timers tick down while it's open (the server's word is fetched now and then).
	task.spawn(function()
		local n = 0
		while alive do
			task.wait(1)
			if not alive or not overlay.Parent then
				break
			end
			n += 1
			if info and not rolling then
				if info.nextIn then
					info.nextIn -= 1
				end
				for id, left in info.left or {} do
					info.left[id] = if left > 1 then left - 1 else nil
				end
				draw()
			end
			if n % 10 == 0 and not rolling then
				refresh()
			end
		end
	end)
	task.spawn(refresh)
	return overlay
end

-- ── The shout-out banner (anyone in the server pulling Legendary or better) ───────────────
local banner: Frame? = nil
local function shout(gui: Instance, s: any)
	if type(s) ~= "table" then
		return
	end
	local t = tierById(s.tier or "legendary", s.kind)
	if banner then
		banner:Destroy()
	end
	local color = Color3.fromHex(t.color)
	local b = Ui.new("Frame", {
		Name = "RollShout",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -90),
		Size = UDim2.new(0.9, 0, 0, 64),
		BackgroundColor3 = DARK,
		ZIndex = 50,
		Parent = gui,
	}, { Ui.corner(16), Ui.stroke(3, color), Ui.new("UISizeConstraint", { MaxSize = Vector2.new(560, 64) }) })
	banner = b
	local who = if s.id == Players.LocalPlayer.UserId then "You" else tostring(s.name)
	Ui.text({ Text = `🎉 {who} pulled a 1 in {RollOdds.commas(s.x)} {s.car}{if s.kind == "auras" then " aura" elseif s.kind == "skins" then " skin" else ""}!`, TextSize = 18, TextScaled = true, ZIndex = 51, Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 30), TextColor3 = color, Stroke = 1.5, StrokeColor = Ui.BLACK, Parent = b })
	Ui.text({ Text = `🍀 Everyone here gets x{RollOdds.SERVER_LUCK} luck for {math.floor((s.seconds or 180) / 60)} minutes!`, Body = true, Weight = "heavy", TextSize = 14, ZIndex = 51, Position = UDim2.fromOffset(10, 36), Size = UDim2.new(1, -20, 0, 20), TextColor3 = Ui.WHITE, Parent = b })
	Sfx.roll.shout()
	task.delay(1.2, Sfx.roll.luckUp)
	TweenService:Create(b, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 70) }):Play()
	task.delay(6, function()
		if b.Parent then
			local tw = TweenService:Create(b, TweenInfo.new(0.3), { Position = UDim2.new(0.5, 0, 0, -90) })
			tw.Completed:Connect(function()
				b:Destroy()
			end)
			tw:Play()
		end
	end)
end

-- The 🎲 button in the top-right row, with a badge of rolls waiting. Also listens for the
-- hub machine's prompt and the server's shout-outs.
function Roll.hudButton(row: Instance, ctx: any): (any) -> ()
	local slot = Ui.new("Frame", { Name = "Roll", Size = UDim2.fromOffset(40, 43), BackgroundTransparency = 1, LayoutOrder = Roll.hudOrder, Parent = row })
	local _, face = Ui.button({ Name = "RollButton", Position = UDim2.fromOffset(2.5, 5.5), Size = UDim2.fromOffset(35, 35), Parent = slot }, "gold", function()
		ctx.open("roll")
	end, { radius = 12, stroke = 2.5, drop = 3, split = 0.5, flat = true })
	Ui.text({ Text = "🎲", TextSize = 20, Size = UDim2.fromScale(1, 1), Parent = face })
	local badge = Ui.new("Frame", { Name = "Badge", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 8, 0, -6), Size = UDim2.fromOffset(24, 18), BackgroundColor3 = Color3.fromHex("#e53935"), Visible = false, ZIndex = 3, Parent = face }, { Ui.corner(9), Ui.stroke(2, Ui.WHITE) })
	local badgeText = Ui.text({ Text = "", TextSize = 11, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = badge })
	local me = Players.LocalPlayer
	-- (pcall: the preview emulator has no prompts.)
	pcall(function()
		ProximityPromptService.PromptTriggered:Connect(function(prompt)
			if prompt:GetAttribute("LuckyRoll") then
				ctx.open("roll")
			end
		end)
	end)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia", 30)
		local ev = remotes and remotes:WaitForChild("RollShout", 30)
		if ev then
			(ev :: RemoteEvent).OnClientEvent:Connect(function(s)
				shout(ctx.gui, s)
			end)
		end
	end)
	local function showBadge()
		local n = me:GetAttribute("Rolls")
		n = if type(n) == "number" and slot.Visible then n else 0
		badge.Visible = n > 0
		Ui.setText(badgeText, if n > 99 then "99+" else tostring(n))
	end
	pcall(function()
		me:GetAttributeChangedSignal("Rolls"):Connect(showBadge)
	end)
	return function(s: any)
		slot.Visible = (s.tutorial or 99) >= require(ReplicatedStorage.Shared.Tutorial).DONE
		showBadge()
	end
end

return Roll
