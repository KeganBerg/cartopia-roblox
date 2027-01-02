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
local TextService = game:GetService("TextService")
local Remote = require(script.Parent.Parent.Remote)
local Thumb = require(script.Parent.Parent.Thumb)
local Icons = require(script.Parent.Parent.Icons) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local Juice = require(script.Parent.Parent.Juice)
local Motion = require(script.Parent.Parent.Motion)
local RarityBg = require(script.Parent.Parent.RarityBg)
local AutoRoll = require(script.Parent.Parent.AutoRoll)
local Notices = require(script.Parent.Parent.Notices) :: any
local LiveDuels = require(script.Parent.Parent.LiveDuels) :: any
local Placement = require(script.Parent.Parent.Placement) :: any
local Kit = require(script.Parent.Parent.Popups.Kit) :: any
local PackOpen = require(script.Parent.Parent.Popups.PackOpen) :: any
local RollShow = require(script.Parent.Parent.Popups.RollShow) :: any
local RollOdds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RollOdds")) :: any
local HttpService = game:GetService("HttpService")
local Auras = require(script.Parent.Parent.Auras)
local Pictures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pictures")) :: any
local SkinShop = require(script.Parent.Parent.SkinShop)
local Data = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("data")) :: any
local Licence = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Licence")) :: any
local AuraTextures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AuraTextures")) :: any
local GameStore = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("store")) :: any

local Roll = {}
Roll.id = "roll"
Roll.hudOrder = 2

local WHY = {
	["no rolls"] = "No rolls left. A new one is on its way!",
	coins = "Not enough coins yet",
	max = "That's the top upgrade",
	slow = "Wait for the reel to stop",
	busy = "Couldn't roll right now. Try again.",
	["not loaded"] = "Your rolls are still loading",
	none = "You don't have that potion",
	["slow down"] = "Wait a moment, then try again",
	["town not loaded"] = "Your town is still loading",
}

local DARK = Color3.fromHex("#141b3a")
local GOLD = Color3.fromHex("#ffc531")
local AUTO_GREEN = Color3.fromHex("#22a447")
local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")

local LUCK_NAMES = {
	level = "Level",
	lucky = "Lucky Potion",
	super = "Super Potion",
	mega = "Mega Potion",
	miracle = "Miracle",
	heavenly = "Heavenly",
	bonus = "Bonus roll",
	server = "Server luck",
	streak = "Roll streak",
	keys = "Golden Keys",
	keyMaster = "Key Master",
	friends = "Friends here",
	event = "Hub event",
	login = "Login streak",
	aura = "Aura",
	rookie = "Rookie Luck",
	session = "Stay Lucky",
	rank = "Luck Rank",
	collector = "Collector",
	dice = "Lucky Dice",
}

-- An upgrade step, x2 to x4: the old value small and grey, a drawn arrow centred between them
-- (the font's own arrow sat low), and the new value big (Kegan, 2026-12-25: "arrows not
-- centered, 4x should be larger"). Widths come from the text itself so the three stay centred.
local function stepValue(from: string, to: string, height: number, big: number): Frame
	local small = math.floor(big * 0.68 + 0.5)
	local function width(text: string, size: number): number
		local ok, got = pcall(TextService.GetTextSize, TextService, text, size, Enum.Font.LuckiestGuy, Vector2.new(1000, 1000))
		return if ok and got then got.X + 2 else #text * size * 0.62
	end
	local aw, gap = math.floor(big * 0.8), 6
	local w1, w2 = width(from, small), width(to, big)
	local total = w1 + gap + aw + gap + w2
	local row = Ui.new("Frame", { Name = "Step", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, height) })
	local x = -total / 2
	Ui.text({ Name = "From", Text = from, TextSize = small, FontFace = Ui.DISPLAY, TextColor3 = Color3.fromHex("#8a94a6"), Position = UDim2.new(0.5, x, 0, 0), Size = UDim2.new(0, w1, 1, 0), Parent = row })
	x += w1 + gap
	local arrow = Ui.new("Frame", { Name = "Arrow", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, x, 0.5, 0), Size = UDim2.fromOffset(aw, aw), Parent = row })
	local t = math.max(3, math.floor(big * 0.16 + 0.5))
	local ink = Color3.fromHex("#8a94a6")
	Ui.new("Frame", { Name = "Shaft", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(1, -t, 0, t), BackgroundColor3 = ink, Parent = arrow }, { Ui.corner(t) })
	local head = aw * 0.5
	local off = head * 0.3536 -- half the bar's reach along each axis at 45 degrees
	for _, s in { -1, 1 } do
		Ui.new("Frame", { Name = "Head", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -off - t * 0.35, 0.5, s * off), Size = UDim2.fromOffset(head, t), Rotation = -s * 45, BackgroundColor3 = ink, Parent = arrow }, { Ui.corner(t) })
	end
	x += aw + gap
	Ui.text({ Name = "To", Text = to, TextSize = big, FontFace = Ui.DISPLAY, TextColor3 = Ui.INK, Position = UDim2.new(0.5, x, 0, 0), Size = UDim2.new(0, w2, 1, 0), Parent = row })
	return row
end

-- A Lucky Dice, drawn: a rounded cube face in the dice's colour with five white pips (also on
-- the level-up card when a new dice opens: Roll.diceArt).
local function diceArt(color: Color3, size: number): Frame
	local face = Ui.new("Frame", { Name = "Dice", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundColor3 = Ui.WHITE, Rotation = -8 }, {
		Ui.new("UICorner", { CornerRadius = UDim.new(0.24, 0) }),
		Ui.gradient("#" .. color:Lerp(Ui.WHITE, 0.35):ToHex(), "#" .. color:Lerp(Ui.BLACK, 0.2):ToHex()),
		Ui.stroke(2, color:Lerp(Ui.BLACK, 0.45)),
	})
	for _, at in { { 0.27, 0.27 }, { 0.73, 0.27 }, { 0.5, 0.5 }, { 0.27, 0.73 }, { 0.73, 0.73 } } do
		Ui.new("Frame", { Name = "Pip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(at[1], at[2]), Size = UDim2.fromScale(0.18, 0.18), BackgroundColor3 = Ui.WHITE, Parent = face }, { Ui.round() })
	end
	return face
end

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
	return if x == math.huge then "—" else `1 in {RollOdds.short(x)}`
end

local KINDS = { { id = "cars", label = "🏎️ Cars" }, { id = "skins", label = "🎨 Skins" }, { id = "auras", label = "✨ Auras" } }

-- 1.84 -> "x1.84", 2 -> "x2".
local function times(v: number): string
	local r = math.floor(v * 100 + 0.5) / 100
	if r == math.floor(r) then
		return `x{math.floor(r)}`
	end
	return "x" .. string.gsub(string.format("%.2f", r), "0$", "")
end

-- The reel's tiles: their size, the step from one to the next, how many, and which one the pull is.
local TILE = 100
local STEP = TILE + 10
-- (Enough either side of the window to fill a phone's wider stage: 4 tiles left of it at rest,
-- 5 right of the pull. With 2 the stage's left side stood empty, Studio check 2026-12-25.)
local REST = 5
local REEL_TILES = 18
local REEL_WIN = 13

-- "1 in 25M" / "77%": a chance in few characters (the odds table and reel).
local function chanceShort(p: number): string
	if p >= 0.5 then
		return `{math.floor(p * 100 + 0.5)}%`
	end
	local x = RollOdds.oneIn(p)
	return if x == math.huge then "—" else `1 in {RollOdds.short(x)}`
end

-- The same chance as a percentage, which Roblox's rules ask for wherever luck is sold: four
-- figures past the first one that isn't 0 ("0.00000008333%", "2.5%"), two for a chance as long as
-- the Empyrean Seraph's ("0.0000000000000001%").
local function percent(p: number): string
	local v = p * 100
	if v <= 0 then
		return "0%"
	end
	local figures = if v < 1e-12 then 1 else 3
	local places = math.clamp(figures - math.floor(math.log10(v)), 0, 20)
	local s = string.format(`%.{places}f`, v)
	if string.find(s, ".", 1, true) then
		s = string.gsub(string.gsub(s, "0+$", ""), "%.$", "")
	end
	return s .. "%"
end

-- A meter's count to show. While the reel spins it never drops: a meter emptying gave the pull away.
local function holder(spinning: () -> boolean): (id: string, n: number) -> number
	local shown: { [string]: number } = {}
	return function(id: string, n: number): number
		if spinning() then
			n = math.max(n, shown[id] or 0)
		end
		shown[id] = n
		return n
	end
end

-- The exact chances of the player's next roll: their luck, or a full meter's sure win.
local function nextChances(info: any): any
	local full = RollOdds.fullMeter(info.jackpot or 0, info.gold or 0, info.dry or 0)
	return if full then RollOdds.chancesFull(info.luck.total, full) else RollOdds.chancesAll(info.luck.total)
end

-- A potion's short name: "Lucky", "Super", "Mega", "Miracle".
local function potionShort(name: string): string
	local s = string.gsub(name, " Lucky Potion$", "")
	s = string.gsub(s, " Potion$", "")
	return s
end

-- Where each potion comes from (the drop odds come from RollOdds.POTIONS).
local POTION_FROM = {
	lucky = "Daily login, daily goal chests, race wins (3 a day)",
	super = "Weekly chests, every 5th level",
	mega = "Crew chests",
	miracle = "Levels 10, 20, 30, 40",
}

-- The same, short enough for an empty potion's button.
local POTION_GET = {
	lucky = "Daily login",
	super = "Weekly chest",
	mega = "Crew chest",
	miracle = "Every 10 lvls",
}

-- Only a roll rarer than the player's best ever is celebrated (Kegan, 2026-12-28: "animations
-- don't need to play for each roll, only when they roll something higher than their previous
-- best"), and the rarer it is, the crazier (Popups/RollShow). Every other roll spins for
-- QUIET_SPIN and shows what it won on the stage; one that's new or Epic-rare stays up longer.
local SMALL = { common = true, uncommon = true, rare = true }
local BEST_SPIN = 1.7
-- A new best doesn't just stop: the reel runs out of speed on the edge of its gold tile, hangs
-- there, and tips over onto it. (The gold tile is in plain sight all along: no false near misses.)
local BEST_HANG, BEST_TIP = 0.55, 0.45
local EDGE = 0.62
local QUIET_SPIN = 0.45
local QUIET_HOLD, QUIET_HOLD_LONG = 0.35, 1.1
-- A new best is being revealed: the shout-out banner waits (it gave the pull away, over the title).
local revealing = false

-- The pictures of what a roll can win: an aura's turning orb, a skin, a part skin on its part, and the
-- pull's own (pull). The auras keep moving until `owner` goes (the menu, or the celebration outside it).
local function artKit(owner: Instance): any
	-- ── Animated pictures for auras and skins ───────────────────────────────────────────────
	-- An aura: a glowing orb in its colours whose light turns, a halo that breathes, its own
	-- picture in the middle (a maple leaf, a snowflake, a bubble...) and three more of it circling
	-- (one mover for every orb in the menu). Leaves and petals tumble, as they do in the world.
	-- Until the pictures are uploaded: an emoji and round sparks.
	local AURA_EMOJI: { [string]: string } = {
		breeze = "💨",
		leaves = "🍁",
		ember = "🔥",
		frost = "❄️",
		thunder = "⚡",
		flamering = "🔥",
		halo = "😇",
		blossom = "🌸",
		galaxy = "🌌",
		supernova = "💥",
		crown = "👑",
		sparkle = "💎",
		raincloud = "🌧️",
		neon = "🟣",
		sandstorm = "🏜️",
		aurora = "🌌",
		comet = "☄️",
		blackhole = "🕳️",
		phoenix = "🦅",
		eclipse = "🌑",
		quasar = "💫",
		bigbang = "💥",
		genesis = "🕊️",
		hellfire = "🔥",
		toxic = "☣️",
		permafrost = "🧊",
		shootingstar = "🌠",
		brass = "🗝️",
		wisp = "🕯️",
		stratosphere = "☁️",
		towncrown = "👑",
	}
	-- An ImageLabel showing aura picture `key` (frame 0 of a flipbook), or nil before it's uploaded.
	local function auraPic(key: string?, props: { [string]: any }): ImageLabel?
		local pic = key and Auras.TEXTURES[key]
		if not pic or pic.id == 0 then
			return nil
		end
		local img = Ui.new("ImageLabel", props) :: ImageLabel
		img.BackgroundTransparency = 1
		img.ScaleType = Enum.ScaleType.Fit
		if pic.grid then
			img.ImageRectSize = Vector2.new(1024 / pic.grid, 1024 / pic.grid)
		end
		Pictures.set(img, "Image", pic.id)
		return img
	end
	local orbs: { any } = {}
	local function auraArt(id: string, color: Color3, size: number): Frame
		local look = Auras.LOOKS[id]
		local colors = if look then look.colors else { "#ffffff" }
		local root = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1 })
		local halo = Ui.new("Frame", { Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.25, 1.25), BackgroundColor3 = Color3.fromHex(colors[1]), BackgroundTransparency = 0.7, Parent = root }, { Ui.round() })
		local haloScale = Ui.new("UIScale", { Parent = halo })
		local core = Ui.new("Frame", { Name = "Core", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, Parent = root }, {
			Ui.round(),
			Ui.stroke(math.max(2, size / 22), color),
		})
		local grad = Ui.new("UIGradient", { Color = Auras.seq(colors), Rotation = 45, Parent = core })
		local icon = look and look.icon
		local grid = icon and Auras.TEXTURES[icon] and Auras.TEXTURES[icon].grid
		local pics: { ImageLabel } = {}
		local mid = auraPic(icon, { Name = "Pic", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.78, 0.78), Parent = core })
		if mid then
			mid.ImageColor3 = Ui.WHITE
			table.insert(pics, mid)
		else
			Ui.text({ Text = AURA_EMOJI[id] or "✨", TextSize = math.floor(size * 0.45), Size = UDim2.fromScale(1, 1), Parent = core })
		end
		local sparks = {}
		for i = 1, 3 do
			local c = Color3.fromHex(colors[(i - 1) % #colors + 1])
			local s = math.max(6, size / 4)
			local sp = auraPic(icon, { Name = "Spark", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(s, s), ZIndex = 2, Parent = root })
			if sp then
				-- The bubble keeps its own rainbow; the rest take the aura's colours.
				sp.ImageColor3 = if icon == "bubble" then Ui.WHITE else c:Lerp(Ui.WHITE, 0.2)
				table.insert(pics, sp)
			else
				sp = Ui.new("Frame", { Name = "Spark", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(math.max(5, size / 9), math.max(5, size / 9)), BackgroundColor3 = c:Lerp(Ui.WHITE, 0.35), ZIndex = 2, Parent = root }, { Ui.round() })
			end
			table.insert(sparks, sp)
		end
		table.insert(orbs, { root = root, grad = grad, halo = haloScale, sparks = sparks, pics = pics, grid = grid, phase = math.random() * 6 })
		return root
	end
	local function moveOrbs(t: number)
		local keep = {}
		for _, o in orbs do
			local r = o.root
			if r.Parent then
				o.grad.Rotation = (t * 120 + o.phase * 40) % 360
				o.halo.Scale = 1 + 0.1 * math.sin(t * 3 + o.phase)
				for i, sp in o.sparks do
					local a = t * 2.2 + o.phase + i * (2 * math.pi / 3)
					sp.Position = UDim2.fromScale(0.5 + math.cos(a) * 0.62, 0.5 + math.sin(a) * 0.62)
					if o.pics[1] and not o.grid then
						sp.Rotation = (a * 40) % 360
					end
				end
				-- Leaves and petals tumbling: step through their flipbook (16 frames, 4 a row).
				if o.grid then
					for i, img in o.pics do
						local f = math.floor(t * 9 + o.phase * 3 + i * 5) % 16
						local cell = 1024 / o.grid
						img.ImageRectOffset = Vector2.new((f % 4) * cell, math.floor(f / 4) * cell)
					end
				end
			end
			-- (A pooled reel picture waits off-screen; anything else gone is dropped.)
			if r.Parent or r:GetAttribute("Key") then
				table.insert(keep, o)
			end
		end
		orbs = keep
	end
	pcall(function()
		local con = RunService.Heartbeat:Connect(function()
			moveOrbs(os.clock())
		end)
		owner.Destroying:Connect(function()
			con:Disconnect()
		end)
	end)
	-- A skin: its swatch (the skin's own picture, with the shop's light sweeping over it) and a
	-- little badge: 🎨 for a body skin, ⚙️ for a part skin.
	local function skinArt(id: string, color: Color3, size: number): Frame
		local def = Data.skinDef(id) or Data.modSkinDef(id)
		local root = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(size, size), BackgroundColor3 = color, Parent = nil }, {
			Ui.round(),
			Ui.stroke(math.max(2, size / 22), Ui.WHITE),
		})
		pcall(SkinShop.swatch, root, id, def and def.swatch)
		local badge = Ui.new("Frame", { Name = "Badge", AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1.05, 1.05), Size = UDim2.fromOffset(size * 0.38, size * 0.38), BackgroundColor3 = color, ZIndex = 3, Parent = root }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
		Ui.text({ Text = if Data.skinDef(id) then "🎨" else "⚙️", TextSize = math.floor(size * 0.22), Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = badge })
		return root
	end

	-- A part (mod) skin on the part itself (Kegan, 2026-12-11: "show the mod part and the
	-- animation on the part"): a GT wing fitted to a car from the library, everything but the
	-- wing taken away, the camera brought in on it. SkinMotion moves the skin in menus too. nil
	-- when the car isn't here yet (the swatch shows instead).
	local MOD_CAR, MOD_PART, MOD_SLOT = "speedster", "gtwing", "spoiler"
	local function modArt(id: string, size: UDim2): ViewportFrame?
		if not (Data.modSkinDef(id) and Thumb.has("Cars", MOD_CAR)) then
			return nil
		end
		return Thumb.new("Cars", MOD_CAR, size, nil, nil, function(m: Model)
			Thumb.dress(m, MOD_CAR, { color = "#2b2f38", finish = "gloss", stripe = nil } :: any, nil, { MOD_PART }, nil, nil, nil, { [MOD_SLOT] = id })
			local keep = m:FindFirstChild(`Mod {MOD_PART}`)
			if not keep then
				return
			end
			for _, c in m:GetChildren() do
				if c ~= keep and not c:IsA("Camera") then
					c:Destroy()
				end
			end
			-- Frame the wing: its parts' box, seen from behind and above, a little to one side.
			local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
			for _, d in keep:GetDescendants() do
				if d:IsA("BasePart") then
					local half = d.Size / 2
					lo = lo:Min(d.Position - half)
					hi = hi:Max(d.Position + half)
				end
			end
			-- (The picture is the model's parent: this can run before Thumb.new returns.)
			local vp = m.Parent
			local cam = if vp and vp:IsA("ViewportFrame") then vp.CurrentCamera else nil
			if cam and lo.X < math.huge then
				local mid, r = (lo + hi) / 2, (hi - lo).Magnitude / 2
				local back = m:GetPivot().LookVector
				local dir = (-back * 1 + Vector3.new(0, 0.7, 0) + m:GetPivot().RightVector * 0.6).Unit
				cam.CFrame = CFrame.lookAt(mid + dir * r * 3.4, mid)
			end
		end)
	end

	-- The pull's exact picture: a car's model, an aura's orb, a skin on a car or a part.
	local function pullArt(got: any, what: string, color: Color3): (boolean, any)
		local ok, vp
		if what == "auras" then
			-- An aura: its glowing orb, turning and sparking.
			ok, vp = true, auraArt(got.model, color, 104)
			vp.Position = UDim2.fromScale(0.5, 0.5)
		elseif what == "skins" and Data.skinDef(got.model) and Thumb.has("Cars", "speedster") then
			-- A body skin, shown on a car.
			ok, vp = pcall(Thumb.car, "speedster", UDim2.fromScale(1, 1), { color = "#e53935", finish = "gloss", stripe = nil } :: any, nil, nil, nil, nil, got.model, nil)
		elseif what == "skins" and Data.modSkinDef(got.model) and Thumb.has("Cars", MOD_CAR) then
			-- A part skin: the part itself wearing it.
			ok, vp = true, modArt(got.model, UDim2.fromScale(1, 1))
		elseif what == "skins" then
			-- The car isn't here yet: the skin's own swatch.
			ok, vp = true, skinArt(got.model, color, 108)
			vp.Position = UDim2.fromScale(0.5, 0.5)
		elseif Thumb.has("Cars", got.model) then
			ok, vp = pcall(Thumb.car, got.model, UDim2.fromScale(1, 1), { color = got.color or "#e53935", finish = got.variant or "gloss", stripe = nil } :: any)
			if not ok then
				ok, vp = pcall(Thumb.new, "Cars", got.model, UDim2.fromScale(1, 1))
			end
		else
			-- The car's model hasn't reached this player yet: a badge, never an empty stage.
			ok, vp = true, Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(110, 110), BackgroundColor3 = color }, {
				Ui.round(),
				Ui.stroke(4, Ui.WHITE),
				Ui.text({ Text = "🚗", TextSize = 54, Size = UDim2.fromScale(1, 1) }),
			})
		end
		return ok, vp
	end
	return { aura = auraArt, skin = skinArt, mod = modArt, pull = pullArt }
end

-- A new best roll's full-screen celebration (Popups/RollShow's garage door, then Popups/PackOpen's
-- card). closed runs when KEEP ROLLING is tapped, or at once if the card fails to draw.
local function celebrate(ctx: any, got: any, pullArt: (any, string, Color3) -> (boolean, any), button: string, closed: () -> ())
	local what = got.kind or "cars"
	local tier = tierById(got.tier, what)
	local shiny = RollOdds.shiny(got.variant)
	local title = (if shiny then shiny.name .. " " else "") .. itemName(what, got.model)
	local color = Color3.fromHex(tier.color)
	local rank = RollOdds.rankOf(tier)
	local level = RollShow.level(got.x)
	local chips = { if got.x < 2 then "Common" else `1 in {RollOdds.short(got.x)}` }
	if not got.dupe then
		table.insert(chips, if what == "cars" then "NEW CAR!" else "NEW!")
	end
	local tint = if shiny then Color3.fromHex(shiny.color) else color
	-- The car itself leads the way there (RollWorlds/Lead); a body skin comes on the car that shows it.
	local car = if what == "cars" and Thumb.has("Cars", got.model)
		then { id = got.model, color = got.color, finish = got.variant }
		elseif what == "skins" and Data.skinDef(got.model) and Thumb.has("Cars", "speedster") then { id = "speedster", skin = got.model }
		else nil
	-- (A card that fails to draw never leaves the machine stuck: rolling carries on.)
	local shown, err = pcall(PackOpen.show, ctx, {
		head = RollShow.head(level),
		charge = RollShow.charge(level, car),
		scene = RollShow.scene(level, got.x, tint, string.sub(tier.id, 1, 6) == "divine", car),
		opener = "orb",
		button = button,
		burst = { rank = RollShow.rank(level), color = tint, rainbow = level >= 7 or string.sub(tier.id, 1, 6) == "divine" },
		items = {
			{
				name = title,
				rank = rank,
				color = tint,
				tag = (if shiny then string.upper(shiny.name) .. " " else "") .. string.upper(tier.name),
				chips = chips,
				art = function(box: Frame, _w: number, _h: number)
					local aok, avp = pullArt(got, what, tint)
					if aok and avp then
						if avp:IsA("ViewportFrame") then
							avp.BackgroundTransparency = 1
						end
						avp.ZIndex = box.ZIndex
						avp.Parent = box
					end
				end,
			},
		},
	}, closed)
	if not shown then
		warn("Lucky Roll: big win card failed: " .. tostring(err))
		closed()
	end
end

-- A new best that came in with the menu closed: celebrated once the player has nothing on
-- (AutoRoll.free) and no menu or other pop-up is up (Popups/Kit's queue). The reel isn't there, so it
-- goes straight to the garage door.
local keepBest: (any, any) -> ()
keepBest = function(ctx: any, got: any)
	if AutoRoll.best ~= got then
		AutoRoll.keep(got)
	end
	Kit.push(ctx, "rollbest", 4, function(done: () -> ())
		local best = AutoRoll.take()
		if not best then
			done()
			return
		end
		revealing = true
		AutoRoll.hold = true
		local owner = Instance.new("Folder")
		owner.Name = "RollArt"
		owner.Parent = ctx.gui
		celebrate(ctx, best, artKit(owner).pull, "Continue", function()
			revealing = false
			AutoRoll.hold = false
			owner:Destroy()
			done()
			-- (One that came in while this was up: it goes next.)
			if AutoRoll.best then
				keepBest(ctx, AutoRoll.best)
			end
		end)
	end, function(): boolean
		return AutoRoll.best ~= nil and not AutoRoll.menu and not Kit.menuOpen(ctx) and not Kit.racing() and not LiveDuels.racing and not Placement.active() and AutoRoll.free()
	end)
end

-- Whether they have been told that AUTO goes on with the menu closed (once a visit).
local autoTold = false

function Roll.open(ctx: any): Instance
	local overlay, sheet, body = Ui.panel(ctx.gui, "🎲 Lucky Roll", { width = 540, height = 700, onClose = ctx.close })
	local alive = true
	-- AUTO stays on when the menu closes: client/AutoRoll does the rolling from there.
	AutoRoll.menu = true
	overlay.Destroying:Connect(function()
		alive = false
		AutoRoll.menu = false
		Juice.releaseMoney()
		if AutoRoll.on and not autoTold then
			autoTold = true
			Notices.toast("🎲 Auto Roll keeps going! Tap the dice to turn it off.", "tip", "autoroll")
		end
	end)
	local list = Ui.scroller({ Name = "List", Size = UDim2.fromScale(1, 1), Parent = body })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 12), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = list })

	local info: any = nil
	local rolling = false
	local held = holder(function()
		return rolling
	end)
	-- Every roll can be a car, a skin or an aura (RollOdds.rollAll); `kind` is only which odds
	-- the table shows.
	local kind = "cars"
	local setKind: (string) -> ()

	-- ── The stage: the reel, then the car ───────────────────────────────────────────────────
	local stage = Ui.new("Frame", { Name = "Stage", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 262), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, Parent = list }, {
		Ui.corner(16),
		Ui.stroke(3, GOLD),
		Ui.gradient("#2a2f6e", "#0c1028"),
	})
	-- The pull's rarity background (client/RarityBg): the stage turns its colour, with a soft glow,
	-- turning rays and sparkles round the car, more of it the rarer the pull. It replaced plain
	-- rings of light on the navy stage (Kegan, 2026-12-14).
	local rarityBg = RarityBg.new(stage, { corner = 16, focus = Vector2.new(0.5, 98 / 262) })
	local carHolder = Ui.new("Frame", { Name = "Car", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 38), Size = UDim2.fromOffset(240, 120), BackgroundTransparency = 1, Parent = stage })
	-- The reel: a strip of picture tiles that slides past the gold window and stops on the pull.
	local reel = Ui.new("Frame", { Name = "Reel", Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, TILE + 8), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 2, Parent = stage })
	local strip = Ui.new("Frame", { Name = "Strip", Position = UDim2.fromOffset(0, 4), Size = UDim2.new(0, 0, 0, TILE), BackgroundTransparency = 1, ZIndex = 2, Parent = reel })
	local window = Ui.new("Frame", { Name = "Window", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.fromOffset(TILE + 10, TILE + 16), BackgroundTransparency = 1, ZIndex = 5, Parent = stage }, {
		Ui.corner(16),
		Ui.stroke(3, GOLD),
	})
	Ui.text({ Name = "Pointer", Text = "▼", TextSize = 18, TextColor3 = GOLD, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(30, 18), ZIndex = 5, Parent = window })
	local tierLabel = Ui.text({ Name = "Tier", Text = "", TextSize = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.new(1, -20, 0, 24), Stroke = 1.5, StrokeColor = Ui.BLACK, Parent = stage })
	-- Waiting for a roll there's no tier, odds or extras line, so the hint sits lower, centred in
	-- the room under the reel, and the stage's contents stay in its middle; a pull's name goes
	-- back up under the picture with its lines below it.
	local IDLE_Y, NAME_Y = 190, 166
	local nameLabel = Ui.text({ Name = "CarName", Text = "Press ROLL!", TextSize = 28, TextScaled = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, IDLE_Y), Size = UDim2.new(1, -24, 0, 34), Stroke = 2, StrokeColor = Ui.BLACK, Parent = stage })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 30, Parent = nameLabel })
	local oddsLabel = Ui.text({ Name = "Odds", Text = "", Body = true, Weight = "heavy", TextSize = 16, TextWrapped = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 202), Size = UDim2.new(1, -24, 0, 22), TextColor3 = Color3.fromHex("#dfe7ff"), Parent = stage })
	-- Under the odds, one centred row: "NEW CAR!" or a dupe's refund with its coin/gem icon,
	-- the car's PI on a pill, a potion drop.
	local extraRow = Ui.new("Frame", { Name = "Extra", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 228), Size = UDim2.new(1, -24, 0, 24), BackgroundTransparency = 1, Parent = stage }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	-- items: { text, icon? (Icons.picture kind), pill? (colour behind the text), color? }
	local function setExtra(items: { any })
		for _, c in extraRow:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		for i, it in items do
			local holder = Ui.new("Frame", { Name = `Bit{i}`, LayoutOrder = i, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), BackgroundTransparency = if it.pill then 0 else 1, BackgroundColor3 = it.pill or Ui.WHITE, Parent = extraRow }, {
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			if it.pill then
				Ui.corner(12).Parent = holder
				Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = holder })
			end
			if it.icon then
				local ic = Icons.picture(it.icon, holder, 22)
				ic.LayoutOrder = 1
			end
			Ui.text({ Name = "Text", Text = it.text, TextSize = 18, Stroke = 1.2, StrokeColor = Ui.BLACK, LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), TextColor3 = it.color or GOLD, Parent = holder })
		end
	end

	-- ── Rolls, luck and the buttons ─────────────────────────────────────────────────────────
	-- On a phone the sheet is short and ROLL and AUTO sat below its fold (Studio check
	-- 2026-12-25): there they lead the bar, right under the stage, and the rolls, luck and Lucky
	-- Meter move down under them. (BTN_Y: the buttons' row; DROP: how far the rest moves.)
	local hudScale = ctx.gui:FindFirstChildOfClass("UIScale")
	local phone = hudScale ~= nil and hudScale.Scale < 0.8
	local BTN_Y = if phone then 8 else 104
	local DROP = if phone then 52 else 0
	local bar = Ui.new("Frame", { Name = "Bar", LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 280), BackgroundColor3 = Ui.WHITE, Parent = list }, { Ui.corner(14), Ui.stroke(2, Ui.EDGE) })
	local rollsText = Ui.text({ Name = "Rolls", Text = "🎲 …", TextSize = 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 8 + DROP), Size = UDim2.new(0.5, -14, 0, 26), Parent = bar })
	local nextText = Ui.text({ Name = "Next", Text = "", Body = true, Weight = "heavy", TextSize = 13, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 34 + DROP), Size = UDim2.new(0.6, -14, 0, 16), Parent = bar })
	-- The luck chip: tap it to see where the luck comes from.
	local luckChip = Ui.new("TextButton", { Name = "Luck", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8 + DROP), Size = UDim2.fromOffset(188, 40), BackgroundColor3 = Color3.fromHex("#3cc85a"), Parent = bar }, { Ui.corner(12), Ui.stroke(2, Color3.fromHex("#1d6b22")) })
	local luckText = Ui.text({ Name = "Text", Text = "🍀 Luck x1", TextSize = 20, TextScaled = true, Position = UDim2.fromOffset(8, 7), Size = UDim2.new(1, -44, 1, -14), Stroke = 1.2, StrokeColor = Color3.fromHex("#0f2a12"), Parent = luckChip })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 20, Parent = luckText })
	local luckInfo = Ui.new("Frame", { Name = "Info", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -7, 0.5, 0), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.15, Parent = luckChip }, { Ui.round() })
	local luckInfoText = Ui.text({ Text = "i", TextSize = 16, TextColor3 = Ui.INK, Size = UDim2.fromScale(1, 1), Parent = luckInfo })

	-- The Lucky Meter: fills with each roll that isn't Epic or rarer; full = the next one is.
	local meterLabel = Ui.text({ Name = "MeterLabel", Text = "🔮 Lucky Meter", TextSize = 15, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 56 + DROP), Size = UDim2.new(0.7, -14, 0, 18), Parent = bar })
	local meterCount = Ui.text({ Name = "MeterCount", Text = "", Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Color3.fromHex("#7b2fd0"), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 56 + DROP), Size = UDim2.new(0.3, 0, 0, 18), Parent = bar })
	local meter = Ui.new("Frame", { Name = "Meter", Position = UDim2.fromOffset(14, 78 + DROP), Size = UDim2.new(1, -28, 0, 14), BackgroundColor3 = Color3.fromHex("#ece4fb"), Parent = bar }, { Ui.corner(7), Ui.stroke(1.5, Color3.fromHex("#d3c2f2")) })
	local meterFill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromHex("#a64dff"), Parent = meter }, { Ui.corner(7) })

	-- The Luck Rank (more luck every 100 rolls, kept), the Gold Meter (a Legendary car) and the
	-- Jackpot Meter (a Divine or Ethereal car), under the buttons.
	local function barRow(y: number, name: string, fill: string, back: string, edge: string, ink: string): (TextLabel, TextLabel, Frame)
		local label = Ui.text({ Name = name .. "Label", Text = "", TextSize = 15, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, y), Size = UDim2.new(0.7, -14, 0, 18), Parent = bar })
		local countText = Ui.text({ Name = name .. "Count", Text = "", Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Color3.fromHex(ink), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, y), Size = UDim2.new(0.3, 0, 0, 18), Parent = bar })
		local track = Ui.new("Frame", { Name = name, Position = UDim2.fromOffset(14, y + 22), Size = UDim2.new(1, -28, 0, 14), BackgroundColor3 = Color3.fromHex(back), Parent = bar }, { Ui.corner(7), Ui.stroke(1.5, Color3.fromHex(edge)) })
		local fillFrame = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromHex(fill), Parent = track }, { Ui.corner(7) })
		return label, countText, fillFrame
	end
	local rankLabel, rankCount, rankFill = barRow(158, "Rank", "#3cc85a", "#e3f6e6", "#9fdcab", "#1d6b22")
	local goldLabel, goldCount, goldFill = barRow(198, "GoldMeter", "#ffb300", "#e8eef6", "#c6d7ee", "#a86f00")
	local jackLabel, jackCount, jackFill = barRow(238, "JackpotMeter", "#ff4fb4", "#fde6f4", "#f5bfe0", "#b01a78")

	local doRoll: () -> ()
	local rollShadow, rollFace = Ui.button({ Name = "RollButton", Position = UDim2.fromOffset(12, BTN_Y), Size = UDim2.new(0.62, -26, 0, 44), Parent = bar }, "green", function()
		if not AutoRoll.on then
			task.spawn(doRoll)
		end
	end, { text = "ROLL", textSize = 24, textShadow = 1.5, radius = 12 })
	local _ = rollShadow
	local autoShadow, autoFace = Ui.button({ Name = "AutoButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, BTN_Y), Size = UDim2.new(0.38, -12, 0, 44), Parent = bar }, "navy", nil, { text = if AutoRoll.on then "AUTO: ON" else "AUTO: OFF", textSize = 17, textShadow = 1.5, radius = 12 })
	local _2 = autoShadow
	-- A shine sweeps across ROLL now and then (the word stays still: it breathed on top of the
	-- press and hover grow, and wobbled); the gold window glows in and out.
	Ui.shine(rollFace, 3)
	-- Every 10th roll: a gold BONUS tag on the button's corner (the word ROLL never changes size).
	local bonusTag = Ui.new("Frame", { Name = "BonusTag", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0, 2), Size = UDim2.fromOffset(74, 22), BackgroundColor3 = GOLD, Visible = false, ZIndex = 6, Parent = rollFace }, { Ui.corner(11), Ui.stroke(2, Ui.WHITE) })
	Ui.text({ Text = "✨ BONUS", TextSize = 13, Body = true, Weight = "heavy", TextColor3 = Color3.fromHex("#5a3a00"), Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = bonusTag })
	local windowStroke = window:FindFirstChildOfClass("UIStroke")
	if windowStroke then
		TweenService:Create(windowStroke, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Thickness = 5 }):Play()
	end

	-- Where the luck comes from (the luck chip opens it): a pill per boost.
	local luckCard = Ui.new("Frame", { Name = "LuckList", LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = Color3.fromHex("#eefbf0"), Visible = false, Parent = list }, {
		Ui.corner(14),
		Ui.stroke(2, Color3.fromHex("#9fdcab")),
	})
	luckCard:SetAttribute("Flat", true)
	local luckHead = Ui.text({ Name = "Head", Text = "", TextSize = 15, TextColor3 = Color3.fromHex("#1d6b22"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 18), Parent = luckCard })
	local luckPills = Ui.new("Frame", { Name = "Pills", Position = UDim2.fromOffset(10, 32), Size = UDim2.new(1, -20, 1, -40), BackgroundTransparency = 1, Parent = luckCard }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 0, 26), CellPadding = UDim2.fromOffset(8, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local luckSeen = ""
	luckChip.Activated:Connect(function()
		luckCard.Visible = not luckCard.Visible
		Ui.setText(luckInfoText, if luckCard.Visible then "×" else "i")
		Sfx.click()
	end)
	local result = Ui.text({ Name = "Result", Text = "", Body = true, TextSize = 14, TextColor3 = RED, TextWrapped = true, LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, Parent = list })

	-- ── Upgrades: Lucky Dice (more luck and a higher cap) and Roll Speed, bought with coins ──
	local upgrade: (string) -> ()
	local setResult: (string?, boolean?) -> ()
	local upHead = Ui.text({ Text = "⬆️ Upgrades", TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 24), Parent = list })
	local _uh = upHead
	local upRow = Ui.new("Frame", { Name = "Upgrades", LayoutOrder = 6, Size = UDim2.new(1, 0, 0, 168), BackgroundTransparency = 1, Parent = list }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.new(0.5, -5, 0, 168), CellPadding = UDim2.fromOffset(10, 0), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local upSeen = ""
	local function drawUpgrades()
		if not info then
			return
		end
		local level = info.level or 1
		local key = `{info.dice or 0}|{info.speed or 0}|{level}`
		if key == upSeen then
			return
		end
		upSeen = key
		for _, c in upRow:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local function tile(order: number, what: string, title: string, color: Color3, value: any, step: any)
			local card = Ui.new("Frame", { Name = what, LayoutOrder = order, BackgroundColor3 = Ui.WHITE, Parent = upRow }, { Ui.corner(14), Ui.stroke(2.5, color) })
			card:SetAttribute("Flat", true)
			local art: GuiObject
			if what == "dice" then
				art = diceArt(color, 38)
			else
				art = Ui.text({ Text = "⏱️", TextSize = 32, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(40, 40) })
			end
			art.Position = UDim2.new(0.5, 0, 0, 30)
			art.Parent = card
			Ui.text({ Name = "Title", Text = title, TextSize = 17, TextColor3 = color:Lerp(Ui.INK, 0.35), Position = UDim2.fromOffset(8, 54), Size = UDim2.new(1, -16, 0, 20), Parent = card })
			Ui.new("UITextSizeConstraint", { MaxTextSize = 17, Parent = card:FindFirstChild("Title") })
			if typeof(value) == "table" then
				local row = stepValue(value[1], value[2], 30, 28)
				row.Name = "Value"
				row.Position = UDim2.fromOffset(0, 76)
				row.Parent = card
			else
				Ui.text({ Name = "Value", Text = value, TextSize = 28, TextColor3 = Ui.INK, Position = UDim2.fromOffset(8, 76), Size = UDim2.new(1, -16, 0, 30), Parent = card })
			end
			local label, kindOf = "MAX", "grey"
			if step then
				if level < step.level then
					label = `LV {step.level}`
				else
					label, kindOf = `💰 {Ui.compact(step.price)}`, "green"
				end
			end
			Ui.buy({ Name = "Buy", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -20, 0, 40), Parent = card }, label, kindOf, function()
				if kindOf == "green" then
					upgrade(what)
				elseif step then
					Sfx.click()
					setResult(`Reach level {step.level} to unlock this`)
				end
			end, 18)
		end
		local dice = info.dice or 0
		local nextDice = RollOdds.DICE[dice + 1]
		local shown = nextDice or RollOdds.DICE[dice]
		tile(1, "dice", shown.name, Color3.fromHex(shown.color), if nextDice then { times(RollOdds.diceLuck(dice)), times(nextDice.luck) } else times(RollOdds.diceLuck(dice)), nextDice)
		local speed = info.speed or 0
		local nextSpeed = RollOdds.SPEEDS[speed + 1]
		tile(2, "speed", "Roll Speed", Color3.fromHex("#2f8bff"), if nextSpeed then { `{RollOdds.rollEvery(speed)}s`, `{nextSpeed.every}s` } else `{RollOdds.rollEvery(speed)}s`, nextSpeed)
	end

	-- ── Your auras: a grid of glowing orbs; tap one you own to wear it ─────────────────────
	local auraArt: (string, Color3, number) -> Frame
	local auraHead = Ui.text({ Text = "✨ Auras", TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 16, Size = UDim2.new(1, 0, 0, 24), Parent = list })
	local auraCard = Ui.new("Frame", { Name = "AuraList", LayoutOrder = 17, Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, Parent = list }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.new(0.25, -6, 0, 100), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local _ = auraHead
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
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		-- The secrets' auras and the events' (never rolled) first, once owned; then the roll's.
		local owned = info.auras or {}
		local tiers = {}
		for _, t in RollOdds.SECRET_AURAS do
			if owned[t.cars[1]] then
				table.insert(tiers, t)
			end
		end
		for _, id in RollOdds.EVENT_AURAS.cars do
			if owned[id] then
				table.insert(tiers, { id = RollOdds.EVENT_AURAS.id, color = RollOdds.EVENT_AURAS.color, luck = 1, special = true, cars = { id } })
			end
		end
		for _, id in RollOdds.STREAK_AURAS.cars do
			if owned[id] then
				table.insert(tiers, { id = RollOdds.STREAK_AURAS.id, color = RollOdds.STREAK_AURAS.color, luck = 1, special = true, cars = { id } })
			end
		end
		for _, t in RollOdds.tiersOf("auras") do
			table.insert(tiers, t)
		end
		local n = 0
		for ti = 1, #tiers do
			local t = tiers[ti]
			local special = t.secret or t.special
			for _, id in t.cars do
				n += 1
				local have = owned[id] or 0
				local on = info.aura == id
				local color = Color3.fromHex(t.color)
				local tile = Ui.new("TextButton", { Name = id, Text = "", AutoButtonColor = false, LayoutOrder = n, BackgroundColor3 = if on then Ui.GILT else Ui.WHITE, Parent = auraCard }, {
					Ui.corner(14),
					Ui.stroke(if on then 3 else 2, if on then GOLD else color, if have > 0 then 0 else 0.5),
				})
				tile:SetAttribute("Flat", true)
				local orb = auraArt(id, color, 40)
				orb.Position = UDim2.new(0.5, 0, 0, 32)
				orb.Parent = tile
				if have == 0 then
					orb.Visible = false
					Ui.text({ Text = "🔒", TextSize = 24, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 32), Size = UDim2.fromOffset(40, 40), TextTransparency = 0.3, Parent = tile })
				end
				Ui.text({ Text = itemName("auras", id), TextSize = 12, TextScaled = true, TextColor3 = if have > 0 then Ui.INK else Ui.MUTED, Position = UDim2.fromOffset(4, 62), Size = UDim2.new(1, -8, 0, 15), Parent = tile })
				Ui.text({
					Name = "State",
					Text = if on then "✅ ON" elseif special then (if (t.luck or 1) > 1 then `🍀 x{t.luck}` else "") elseif have > 1 then `x{have}` elseif have > 0 then "" else chanceShort(RollOdds.chancesAll(1).auras[t.id].car),
					Body = true,
					Weight = "heavy",
					TextSize = 12,
					TextColor3 = if on then GREEN else color:Lerp(Ui.INK, 0.4),
					Position = UDim2.fromOffset(4, 79),
					Size = UDim2.new(1, -8, 0, 15),
					Parent = tile,
				})
				if have > 0 then
					-- (Named "Wear": the click test finds it.)
					local hit = Ui.new("TextButton", { Name = "Wear", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = tile })
					hit.Activated:Connect(function()
						wear(if on then nil else id)
					end)
				end
			end
		end
		auraCard.Size = UDim2.new(1, 0, 0, math.ceil(n / 4) * 108 - 8)
	end

	-- ── Potions: four tiles in a row; where they come from sits behind the "i" button ──────
	local function header(order: number, text: string, button: string?, onClick: (() -> ())?): TextLabel?
		local row = Ui.new("Frame", { Name = "Head", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = list })
		Ui.text({ Text = text, TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(0.6, 0, 1, 0), Parent = row })
		if not button then
			return nil
		end
		local b = Ui.new("TextButton", { Name = "More", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(40, 28), BackgroundColor3 = Color3.fromHex("#e8eefc"), Parent = row }, {
			Ui.corner(14),
			Ui.stroke(1.5, Ui.EDGE),
		})
		local label = Ui.text({ Text = button, TextSize = 15, TextColor3 = Ui.BLUE, Size = UDim2.fromScale(1, 1), Parent = b })
		b.Activated:Connect(function()
			Sfx.click()
			if onClick then
				onClick()
			end
		end)
		return label
	end
	local sourcesCard: Frame
	local sourcesLabel = header(7, "🧪 Potions", "❓", function()
		sourcesCard.Visible = not sourcesCard.Visible
	end)
	local potionRow = Ui.new("Frame", { Name = "Potions", LayoutOrder = 8, Size = UDim2.new(1, 0, 0, 132), BackgroundTransparency = 1, Parent = list }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.new(0.25, -6, 0, 132), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local potionCards: { [string]: any } = {}
	local drink: (string) -> ()
	local craft: (string) -> ()
	for i, p in RollOdds.POTIONS do
		if p.craft then
			continue
		end
		local color = Color3.fromHex(p.color)
		local card = Ui.new("Frame", { Name = p.id, LayoutOrder = i, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, Parent = potionRow }, { Ui.corner(14), Ui.stroke(2.5, color) })
		local icon = Ui.text({ Name = "Icon", Text = p.icon, TextSize = 30, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 34), Parent = card })
		local count = Ui.new("Frame", { Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(30, 20), BackgroundColor3 = color, Visible = false, ZIndex = 3, Parent = card }, { Ui.corner(10), Ui.stroke(1.5, Ui.WHITE) })
		local countText = Ui.text({ Text = "", TextSize = 13, Size = UDim2.fromScale(1, 1), ZIndex = 3, Stroke = 1, StrokeColor = color:Lerp(Ui.BLACK, 0.5), Parent = count })
		Ui.text({ Text = times(p.luck), TextSize = 24, TextColor3 = color, Stroke = 1.5, StrokeColor = color:Lerp(Ui.BLACK, 0.45), Position = UDim2.fromOffset(4, 40), Size = UDim2.new(1, -8, 0, 24), Parent = card })
		-- One line under the multiplier: how long it lasts, or the time left while it's on.
		local plain = if p.seconds then `⏱ {math.floor(p.seconds / 60)}m` else "🎲 1"
		local status = Ui.text({ Name = "Status", Text = plain, Body = true, Weight = "heavy", TextSize = 13, TextColor3 = Ui.MUTED, Position = UDim2.fromOffset(4, 66), Size = UDim2.new(1, -8, 0, 16), Parent = card })
		local _s, face = Ui.buy({ Name = "Drink", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -16, 0, 30), Parent = card }, "Drink", "green", function()
			drink(p.id)
		end, 14)
		-- None left: where to get more, in the button's place (tap for the full list).
		local empty = Ui.new("TextButton", { Name = "Empty", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -16, 0, 30), BackgroundColor3 = Color3.fromHex("#e6ebf5"), Parent = card }, { Ui.corner(10) })
		Ui.text({ Text = POTION_GET[p.id] or "Get more", Body = true, Weight = "heavy", TextSize = 13, TextColor3 = Ui.MUTED, TextWrapped = true, Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -8, 1, 0), Parent = empty })
		empty.Activated:Connect(function()
			Sfx.click()
			sourcesCard.Visible = true
		end)
		potionCards[p.id] = { count = count, countText = countText, status = status, plain = plain, icon = icon, face = face, shadow = _s, empty = empty }
	end
	-- Crafting: five Miracle Potions make a Heavenly Potion (x1,000 for one roll), one wide card
	-- under the four potions with the recipe, CRAFT and Drink.
	local heav = RollOdds.potion("heavenly")
	local hColor = Color3.fromHex(heav.color)
	local craftCard = Ui.new("Frame", { Name = "Craft", LayoutOrder = 9, Size = UDim2.new(1, 0, 0, 104), BackgroundColor3 = Ui.WHITE, Parent = list }, {
		Ui.corner(14),
		Ui.stroke(2.5, hColor),
		Ui.gradient("#fff4fb", "#ffffff"),
	})
	craftCard:SetAttribute("Flat", true)
	Ui.text({ Name = "Icon", Text = heav.icon, TextSize = 40, Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(56, 104), Parent = craftCard })
	local hCount = Ui.new("Frame", { Name = "Count", Position = UDim2.fromOffset(50, 10), Size = UDim2.fromOffset(30, 20), BackgroundColor3 = hColor, Visible = false, ZIndex = 3, Parent = craftCard }, { Ui.corner(10), Ui.stroke(1.5, Ui.WHITE) })
	local hCountText = Ui.text({ Text = "", TextSize = 13, Size = UDim2.fromScale(1, 1), ZIndex = 3, Stroke = 1, StrokeColor = hColor:Lerp(Ui.BLACK, 0.5), Parent = hCount })
	Ui.text({ Name = "Title", Text = heav.name, TextSize = 18, TextColor3 = hColor:Lerp(Ui.INK, 0.35), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(88, 14), Size = UDim2.new(1, -232, 0, 22), Parent = craftCard })
	Ui.text({ Name = "Luck", Text = `x{Ui.commas(heav.luck)}`, TextSize = 26, TextColor3 = hColor, Stroke = 1.5, StrokeColor = hColor:Lerp(Ui.BLACK, 0.45), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(88, 38), Size = UDim2.fromOffset(110, 28), Parent = craftCard })
	local recipe = Ui.text({ Name = "Recipe", Text = "", Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(88, 70), Size = UDim2.new(1, -232, 0, 18), Parent = craftCard })
	local craftShadow, craftFace = Ui.buy({ Name = "CraftButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(124, 36), Parent = craftCard }, "Craft", "green", function()
		craft("heavenly")
	end, 16)
	local craftLocked = Ui.new("Frame", { Name = "CraftLocked", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(124, 36), BackgroundColor3 = Color3.fromHex("#e6ebf5"), Parent = craftCard }, { Ui.corner(10) })
	Ui.text({ Text = "Craft", TextSize = 16, TextColor3 = Ui.MUTED, Size = UDim2.fromScale(1, 1), Parent = craftLocked })
	local hDrinkShadow, hDrinkFace = Ui.buy({ Name = "Drink", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 56), Size = UDim2.fromOffset(124, 36), Parent = craftCard }, "Drink", "green", function()
		drink("heavenly")
	end, 16)
	local hOn = Ui.text({ Name = "On", Text = "✅ Next roll", Body = true, Weight = "heavy", TextSize = 14, TextColor3 = GREEN, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 56), Size = UDim2.fromOffset(124, 36), Visible = false, Parent = craftCard })
	local _cf, _hf = craftFace, hDrinkFace
	local function drawCraft()
		if not info then
			return
		end
		local need = heav.craft.n
		local have = info.potions[heav.craft.from] or 0
		local own = info.potions.heavenly or 0
		local on = (info.heavenly or 0) > 0
		recipe.Text = `🌟 {math.min(have, need)} / {need} Miracle Potions`
		craftShadow.Visible = have >= need
		craftLocked.Visible = have < need
		hCount.Visible = own > 0
		Ui.setText(hCountText, `x{own}`)
		hDrinkShadow.Visible = own > 0 and not on
		hOn.Visible = on
	end

	-- Where potions come from, and the other kinds of luck.
	sourcesCard = Ui.new("Frame", { Name = "Sources", LayoutOrder = 10, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromHex("#f4f7ff"), Visible = false, Parent = list }, {
		Ui.corner(14),
		Ui.stroke(2, Ui.EDGE),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }),
		Ui.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	sourcesCard:SetAttribute("Flat", true)
	sourcesCard:GetPropertyChangedSignal("Visible"):Connect(function()
		if sourcesLabel then
			Ui.setText(sourcesLabel, if sourcesCard.Visible then "✕" else "❓")
		end
	end)
	local function sourceRow(order: number, icon: string, title: string, text: string)
		local row = Ui.new("Frame", { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, Parent = sourcesCard })
		Ui.text({ Text = icon, TextSize = 20, Size = UDim2.fromOffset(28, 36), Parent = row })
		Ui.text({ Text = title, TextSize = 14, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(34, 1), Size = UDim2.new(1, -34, 0, 17), Parent = row })
		Ui.text({ Text = text, Body = true, TextSize = 12, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(34, 18), Size = UDim2.new(1, -34, 0, 16), Parent = row })
	end
	for i, p in RollOdds.POTIONS do
		if p.craft then
			sourceRow(i, p.icon, potionShort(p.name), `Craft one from {p.craft.n} Miracle Potions`)
		else
			sourceRow(i, p.icon, potionShort(p.name), `{POTION_FROM[p.id] or ""}, or 1 in {RollOdds.short(p.drop)} rolls`)
		end
	end
	sourceRow(9, "🍀", "More luck", "Roll streaks, Golden Keys, friends or crewmates here, hub events, playing days in a row")
	sourceRow(10, "🌱", "Rookie Luck x2", "Your first 2 hours of play")
	sourceRow(11, "⏳", "Stay Lucky", "+10% every 10 minutes you stay, up to x1.5")
	sourceRow(12, "⭐", "Luck Rank", "+1% every 100 rolls, kept forever, up to x1.5")
	sourceRow(13, "📚", "Collector", "+0.5% for every different car, skin and aura you own, up to x1.5")

	-- ── The odds table: one line a tier, the items behind "Show all" ───────────────────────
	local showItems = false
	local drawOdds: () -> ()
	local itemsLabel = header(11, "📊 Odds", "👁", function()
		showItems = not showItems
		drawOdds()
	end)
	local oddsCard = Ui.new("Frame", { Name = "OddsTable", LayoutOrder = 12, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Ui.WHITE, Parent = list }, {
		Ui.corner(14),
		Ui.stroke(2, Ui.EDGE),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }),
		Ui.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local kindRow = Ui.new("Frame", { Name = "Kinds", LayoutOrder = -1, Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, Parent = oddsCard })
	Ui.seg(kindRow, { Size = UDim2.new(1, 0, 0, 34) }, KINDS, kind, function(id: string)
		setKind(id)
	end)
	local oddsHead = Ui.new("Frame", { Name = "Columns", LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Parent = oddsCard })
	Ui.text({ Text = "Base", Body = true, Weight = "heavy", TextSize = 12, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -156, 0, 0), Size = UDim2.fromOffset(104, 16), Parent = oddsHead })
	Ui.text({ Text = "🍀 You", Body = true, Weight = "heavy", TextSize = 12, TextColor3 = GREEN, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(104, 16), Parent = oddsHead })
	local nowLabels: { [string]: TextLabel } = {}
	local nowPercents: { [string]: TextLabel } = {}
	local oddsRows: { Instance } = {}
	-- The rows for what's being rolled, rarest first. The last tier shares what's left.
	drawOdds = function()
		for _, r in oddsRows do
			r:Destroy()
		end
		table.clear(oddsRows)
		table.clear(nowLabels)
		table.clear(nowPercents)
		if itemsLabel then
			Ui.setText(itemsLabel, if showItems then "✕" else "👁")
		end
		for i, t in RollOdds.tiersOf(kind) do
			local tall = showItems
			local row = Ui.new("Frame", { Name = t.id, LayoutOrder = i, Size = UDim2.new(1, 0, 0, if tall then 60 else 42), BackgroundTransparency = 1, Parent = oddsCard })
			table.insert(oddsRows, row)
			local color = Color3.fromHex(t.color)
			local tag = Ui.new("Frame", { Name = "Tier", Position = UDim2.fromOffset(0, 9), Size = UDim2.fromOffset(104, 24), BackgroundColor3 = Ui.WHITE, Parent = row }, { Ui.corner(12), Ui.gradient(t.color, "#" .. color:Lerp(Ui.BLACK, 0.18):ToHex()) })
			Ui.text({ Text = t.name, TextSize = 14, Size = UDim2.fromScale(1, 1), Stroke = 1.4, StrokeColor = color:Lerp(Ui.BLACK, 0.55), Parent = tag })
			if kind == "auras" and (t.luck or 1) > 1 then
				Ui.text({ Text = `+{math.floor((t.luck - 1) * 100 + 0.5)}% luck`, Body = true, Weight = "heavy", TextSize = 12, TextColor3 = GREEN, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(112, 6), Size = UDim2.fromOffset(80, 16), Parent = row })
			end
			local base = RollOdds.chancesAll(1)[kind][t.id].car
			Ui.text({ Text = chanceShort(base), Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -156, 0, 5), Size = UDim2.fromOffset(104, 18), Parent = row })
			nowLabels[t.id] = Ui.text({ Text = "", Body = true, Weight = "heavy", TextSize = 14, TextColor3 = GREEN, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 5), Size = UDim2.fromOffset(104, 18), Parent = row })
			-- (Under each, the same chance as a percentage.)
			Ui.text({ Name = "BasePercent", Text = percent(base), Body = true, TextSize = 12, TextColor3 = Ui.MUTED, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -156, 0, 22), Size = UDim2.fromOffset(150, 16), Parent = row })
			nowPercents[t.id] = Ui.text({ Name = "NowPercent", Text = "", Body = true, TextSize = 12, TextColor3 = GREEN, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 22), Size = UDim2.fromOffset(136, 16), Parent = row })
			if tall then
				local names = {}
				for _, m in t.cars do
					table.insert(names, itemName(kind, m))
				end
				Ui.text({ Text = table.concat(names, ", "), Body = true, TextSize = 11, TextColor3 = Ui.MUTED, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(4, 42), Size = UDim2.new(1, -4, 0, 15), Parent = row })
			end
		end
		if info then
			local c = nextChances(info)[kind]
			for id, l in nowLabels do
				l.Text = chanceShort(c[id].car)
				nowPercents[id].Text = percent(c[id].car)
			end
		end
	end
	drawOdds()

	local shinyNote = Ui.text({
		Text = "Shiny: ✨ 10x  💎 100x  🌌 1,000x rarer",
		Body = true,
		TextSize = 12,
		TextColor3 = Ui.MUTED,
		TextWrapped = true,
		LayoutOrder = 99,
		Size = UDim2.new(1, 0, 0, 30),
		Parent = oddsCard,
	})
	Ui.text({ Name = "Rounded", Text = "Chances are for each item, rounded, so they may not add up to exactly 100%.", Body = true, TextSize = 12, TextColor3 = Ui.MUTED, TextWrapped = true, LayoutOrder = 100, Size = UDim2.new(1, 0, 0, 30), Parent = oddsCard })
	-- ── This week's rarest pulls ────────────────────────────────────────────────────────────
	Ui.text({ Text = "🏆 Top pulls this week", TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 13, Size = UDim2.new(1, 0, 0, 24), Parent = list })
	local boardCard = Ui.new("Frame", { Name = "Board", LayoutOrder = 14, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Ui.WHITE, Parent = list }, {
		Ui.corner(14),
		Ui.stroke(2, Ui.EDGE),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }),
		Ui.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local bestText = Ui.text({ Name = "Best", Text = "", Body = true, TextSize = 13, TextColor3 = Ui.MUTED, LayoutOrder = 15, Size = UDim2.new(1, 0, 0, 18), Parent = list })

	-- Redrawn only when the board changed (refresh runs every 10 s, also while scrolled down to it).
	local boardSeen: string? = nil
	local function drawBoard(rows: { any }?)
		local key = HttpService:JSONEncode(rows or {})
		if key == boardSeen then
			return
		end
		boardSeen = key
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

	setResult = function(text: string?, good: boolean?)
		result.Visible = text ~= nil
		result.Text = text or ""
		result.TextColor3 = if good then GREEN else RED
	end

	-- Shows the stash, luck, potions and odds from the server's info.
	local function draw()
		if not info then
			return
		end
		Ui.setText(rollsText, `🎲 {info.rolls}`)
		nextText.Text = if info.nextIn then `+1 in {math.max(0, math.ceil(info.nextIn))}s` else "FULL"
		local luck = info.luck
		Ui.setText(luckText, `🍀 Luck {times(luck.total)}`)
		-- The luck card: a pill per boost (redrawn only when one changes).
		local bits = {}
		for _, b in luck.bits do
			if b.luck ~= 1 then
				local name = LUCK_NAMES[b.id] or b.id
				local left = info.left and info.left[b.id]
				table.insert(bits, `{name} {times(b.luck)}{if left then `  {Ui.clock(left)}` else ""}`)
			end
		end
		luckHead.Text = `🍀 {times(luck.total)}` .. (if luck.raw > luck.total then " MAX" else `   Max {times(luck.cap or RollOdds.MAX_LUCK)}`)
		if #bits == 0 then
			table.insert(bits, "🧪 Drink a potion!")
		end
		local key = table.concat(bits, "|")
		if key ~= luckSeen then
			luckSeen = key
			for _, ch in luckPills:GetChildren() do
				if ch:IsA("Frame") then
					ch:Destroy()
				end
			end
			for i, b in bits do
				local pill = Ui.new("Frame", { Name = "Pill", LayoutOrder = i, BackgroundColor3 = Ui.WHITE, Parent = luckPills }, { Ui.corner(13), Ui.stroke(1.5, Color3.fromHex("#9fdcab")) })
				Ui.text({ Text = b, Body = true, Weight = "heavy", TextSize = 12, TextColor3 = Color3.fromHex("#1d6b22"), TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), Parent = pill })
			end
			luckCard.Size = UDim2.new(1, 0, 0, 40 + math.ceil(#bits / 2) * 32)
		end
		local dry, pity = held("dry", info.dry or 0), info.pity or RollOdds.PITY
		meterFill.Size = UDim2.fromScale(math.clamp(dry / pity, 0, 1), 1)
		if dry >= pity then
			meterLabel.Text = "🔮 FULL! Next: Epic+"
			meterCount.Text = `{pity} / {pity}`
		else
			meterLabel.Text = "🔮 Lucky Meter → Epic"
			meterCount.Text = `{dry} / {pity}`
		end
		local rank, top = info.rank or 0, info.rankTop or 50
		rankLabel.Text = `⭐ Luck Rank {rank}  +{rank}%`
		if rank >= top then
			rankFill.Size = UDim2.fromScale(1, 1)
			rankCount.Text = "MAX"
		else
			local step = RollOdds.RANK_STEP
			local into = step - (info.rankIn or step)
			rankFill.Size = UDim2.fromScale(math.clamp(into / step, 0, 1), 1)
			rankCount.Text = `{into} / {step}`
		end
		local gold, goldPity = held("gold", info.gold or 0), info.goldPity or RollOdds.GOLD_PITY
		goldFill.Size = UDim2.fromScale(math.clamp(gold / goldPity, 0, 1), 1)
		goldLabel.Text = if gold >= goldPity then "🏆 FULL! Next: Legendary" else "🏆 Gold Meter → Legendary"
		goldCount.Text = `{Ui.commas(math.min(gold, goldPity))} / {Ui.commas(goldPity)}`
		local jack, jackPity = held("jackpot", info.jackpot or 0), info.jackpotPity or RollOdds.JACKPOT_PITY
		jackFill.Size = UDim2.fromScale(math.clamp(jack / jackPity, 0, 1), 1)
		jackLabel.Text = if jack >= jackPity then "👑 FULL! Next: Divine or Ethereal" else "👑 Jackpot Meter → Divine or Ethereal"
		jackCount.Text = `{Ui.commas(math.min(jack, jackPity))} / {Ui.commas(jackPity)}`
		luckChip.BackgroundColor3 = if luck.total >= 10 then Color3.fromHex("#ffb300") elseif luck.total >= 2 then Color3.fromHex("#2f8bff") else Color3.fromHex("#3cc85a")
		bonusTag.Visible = info.bonusIn == 1
		for id, c in potionCards do
			local n = info.potions[id] or 0
			local left = info.left and info.left[id]
			local on = left ~= nil or (id == "miracle" and (info.miracle or 0) > 0)
			c.count.Visible = n > 0
			Ui.setText(c.countText, `x{n}`)
			c.status.Text = if left then `✅ {Ui.clock(left)}` elseif on then "✅ ON" else c.plain
			c.status.TextColor3 = if on then GREEN else Ui.MUTED
			c.icon.TextTransparency = if n > 0 or on then 0 else 0.45
			c.shadow.Visible = n > 0
			c.empty.Visible = n == 0
		end
		drawAuras()
		drawUpgrades()
		drawCraft()
		-- (Nor do these change while it spins, for the same reason.)
		local c = nextChances(info)[kind]
		for id, l in if rolling then {} else nowLabels do
			l.Text = chanceShort(c[id].car)
			nowPercents[id].Text = percent(c[id].car)
		end
		-- (Not while the reel spins: a new best here gave the pull away.)
		if not rolling then
			local best = info.best
			local shiny = best and RollOdds.shiny(best.variant)
			bestText.Text = if best then `⭐ Your best: {if shiny then shiny.name .. " " else ""}{itemName(best.kind, best.model)}, {if best.x < 2 then "most rolls" else `1 in {RollOdds.short(best.x)}`}` else ""
		end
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

	local arts = artKit(overlay)
	auraArt = arts.aura
	local skinArt, modArt, pullArt = arts.skin, arts.mod, arts.pull
	RollShow.preload()

	-- ── The reel's tiles ────────────────────────────────────────────────────────────────────
	-- A tile's picture: the car itself (from the model library), or a badge for a skin, an aura or
	-- a car whose model hasn't reached this player yet. Plain car pictures are kept for the next
	-- spin rather than built again; the pull's own (its paint and shiny finish) is not.
	local artPool: { [string]: { Instance } } = {}
	local function art(what: string, id: string, t: any, look: any?): Instance
		local key = what .. ":" .. id
		if not look then
			local free = artPool[key]
			if free and #free > 0 then
				return table.remove(free) :: Instance
			end
		end
		local color = Color3.fromHex(t.color)
		local a: Instance
		if what == "cars" and Thumb.has("Cars", id) then
			local def = Data.carDef(id)
			local paint = if def and def.colors then def.colors[1] else "#e53935"
			local ok, vp = false, nil
			if look then
				ok, vp = pcall(Thumb.car, id, UDim2.fromScale(1, 1), { color = look.color or paint, finish = look.variant or "gloss", stripe = nil } :: any)
			end
			a = if ok and vp then vp else Thumb.new("Cars", id, UDim2.fromScale(1, 1), Color3.fromHex(paint))
		elseif what == "auras" then
			a = auraArt(id, color, 60)
		elseif what == "skins" then
			a = modArt(id, UDim2.fromScale(1, 1)) or skinArt(id, color, 64)
		else
			a = Ui.text({ Text = "🚗", TextSize = 44, Size = UDim2.new(1, 0, 1, -10) })
		end
		a.Name = "Art"
		if not look then
			a:SetAttribute("Key", key)
		end
		return a
	end
	-- A tile's "1 in X": the same base odds the odds table shows (luck not counted).
	local oddsText: { [string]: string } = {}
	local function tileOdds(kind: string, t: any): string
		local key = kind .. ":" .. t.id
		local s = oddsText[key]
		if not s then
			local c = RollOdds.chancesAll(1)[kind]
			s = if c and c[t.id] then chanceShort(c[t.id].car) else ""
			oddsText[key] = s
		end
		return s
	end
	local tiles: { any } = {}
	local reelItems: { any } = {}
	local reelKind = ""
	local centre = REST
	local function fillStrip(what: string, items: { any })
		for i, it in items do
			local tile = tiles[i]
			if not tile then
				local f = Ui.new("Frame", { Name = `Tile{i}`, Position = UDim2.fromOffset((i - 1) * STEP, 0), Size = UDim2.fromOffset(TILE, TILE), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.82, ZIndex = 2, Parent = strip }, { Ui.corner(14) })
				local stroke = Ui.stroke(2.5, Ui.WHITE)
				stroke.Parent = f
				-- The tier's colour as a pill along the bottom, with the item's "1 in X" on it (6 short
				-- of the tile: at 10 short "1 in 2.5K" came within 2.4px of its ends).
				local band = Ui.new("Frame", { Name = "Band", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, -6, 0, 22), BackgroundColor3 = Ui.WHITE, ZIndex = 4, Parent = f }, { Ui.corner(11) })
				-- (Ui.text lifts Luckiest Guy's high capitals to the middle itself: no extra drop.)
				local odds = Ui.text({ Name = "Odds", Text = "", TextSize = 16, Stroke = 1.5, StrokeColor = Ui.BLACK, StrokeTransparency = 0.35, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = band })
				tile = { frame = f, stroke = stroke, band = band, odds = odds }
				tiles[i] = tile
			end
			local old = tile.frame:FindFirstChild("Art")
			if old then
				local k = old:GetAttribute("Key")
				old.Parent = nil
				if type(k) == "string" then
					artPool[k] = artPool[k] or {}
					table.insert(artPool[k], old)
				else
					old:Destroy()
				end
			end
			-- (A new best stops on a gold "?": what it is comes with the celebration.)
			local color = if it.mystery then GOLD else Color3.fromHex(it.tier.color)
			tile.stroke.Color = color
			tile.band.BackgroundColor3 = color
			tile.odds.Text = if it.mystery then "NEW BEST" else tileOdds(it.kind or what, it.tier)
			tile.frame.BackgroundColor3 = color
			if it.mystery then
				Ui.text({ Name = "Art", Text = "?", TextSize = 64, TextColor3 = GOLD, Stroke = 4, StrokeColor = Ui.BLACK, Size = UDim2.new(1, 0, 1, -20), ZIndex = 3, Parent = tile.frame })
			else
				art(it.kind or what, it.id, it.tier, it.look).Parent = tile.frame
			end
		end
		reelItems = items
		reelKind = what
	end
	-- Tile `at` (1 = the first; fractions in between) under the gold window.
	local function placeStrip(at: number)
		strip.Position = UDim2.new(0.5, -TILE / 2 - (at - 1) * STEP, 0, 4)
		-- (Each tile swells as it passes the window and shrinks away again: a wheel, not a tape.)
		if Motion.live() then
			for i, tile in tiles do
				local off = math.abs(i - at)
				if off < 5 then
					local s = tile.swell
					if not s then
						Ui.centre(tile.frame)
						s = Ui.new("UIScale", { Parent = tile.frame })
						tile.swell = s
					end
					s.Scale = 1.04 - 0.2 * math.min(1, off / 2.5)
				end
			end
		end
	end
	-- A strip of random tiles from every tier (rare ones too, so the reel teases big pulls).
	local function randomItems(_what: string?): { any }
		local pool = {}
		for _, k in RollOdds.KINDS do
			for _, t in RollOdds.tiersOf(k) do
				for _, m in t.cars do
					table.insert(pool, { id = m, tier = t, kind = k })
				end
			end
		end
		local items = {}
		for i = 1, REEL_TILES do
			items[i] = pool[math.random(1, #pool)]
		end
		return items
	end
	-- The machine at rest: a strip of what this tab rolls.
	local thumb: Instance? = nil
	local function idleReel()
		if thumb then
			thumb:Destroy()
			thumb = nil
		end
		rarityBg:hide()
		fillStrip("all", randomItems())
		centre = REST
		placeStrip(centre)
		reel.Visible = true
		window.Visible = true
		tierLabel.Text = ""
		nameLabel.Text = "Press ROLL!"
		nameLabel.Position = UDim2.new(0.5, 0, 0, IDLE_Y)
		nameLabel.TextColor3 = Ui.WHITE
		setExtra({})
	end

	-- The menu's sheet shrinking away (for the full-screen card) and coming back.
	local shadow = sheet.Parent :: GuiObject
	local function showSheet(on: boolean)
		local s = Motion.scaleOf(shadow)
		if not Motion.live() then
			shadow.Visible = on
			return
		end
		if on then
			shadow.Visible = true
			Motion.tween(s, 0.22, { Scale = 1 }, "Quad")
		else
			Motion.tween(s, 0.16, { Scale = 0.85 }, "Quad", "In")
			task.wait(0.16)
			shadow.Visible = false
		end
	end

	-- An ordinary roll's arrival on the stage (Kegan, 2027-01-02: "make reveals more exciting in general
	-- for rolls"): a car drives in and brakes to a stop, smoke off its tyres; anything else drops in. 1 in
	-- 100 and up throws paper in its colour, 1 in 1,000 swings two searchlights over it, and 1 in
	-- 10,000 keeps the paper coming. All of it inside the stage and its moment: rolling never waits.
	local smoke: { ImageLabel } = {}
	local beams: { ImageLabel } = {}
	local home = carHolder.Position
	local function arrive(got: any, what: string, color: Color3)
		if not Motion.live() then
			return
		end
		local x = got.x
		if what == "cars" then
			carHolder.Position = home + UDim2.fromOffset(-430, 0)
			carHolder.Rotation = -3
			TweenService:Create(carHolder, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0), { Position = home }):Play()
			-- (Nose down as it brakes, then level.)
			task.delay(0.17, function()
				if alive then
					carHolder.Rotation = 2.6
					TweenService:Create(carHolder, TweenInfo.new(0.4, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
				end
			end)
			for i = 1, 4 do
				local puff = smoke[i]
				if not puff then
					puff = Ui.new("ImageLabel", { Name = "Smoke", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ImageColor3 = Color3.fromHex("#e6eaf5"), ZIndex = 1, Parent = stage }) :: ImageLabel
					local tex = AuraTextures.stormpuff
					if tex and tex.id ~= 0 then
						Pictures.set(puff, "Image", tex.id)
					end
					smoke[i] = puff
				end
				puff.Position = UDim2.new(0.5, -150 + i * 34, 0, 146)
				puff.Size = UDim2.fromOffset(30, 24)
				puff.ImageTransparency = 1
				task.delay(0.1 + i * 0.03, function()
					if alive then
						puff.ImageTransparency = 0.45
						TweenService:Create(puff, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Position = UDim2.new(0.5, -210 + i * 30, 0, 128 - i * 5), Size = UDim2.fromOffset(104, 82), ImageTransparency = 1 }):Play()
					end
				end)
			end
		else
			carHolder.Rotation = 0
			carHolder.Position = home + UDim2.fromOffset(0, -150)
			TweenService:Create(carHolder, TweenInfo.new(0.42, Enum.EasingStyle.Bounce), { Position = home }):Play()
		end
		if x < 100 then
			return
		end
		local paper = { color:ToHex(), color:Lerp(Ui.WHITE, 0.5):ToHex(), "ffffff" }
		local function throw(count: number, power: number)
			local c = if alive then Juice.centerOf(carHolder) else nil
			if c then
				Juice.confetti(c, { count = count, power = power, spread = 2.4, colors = paper, quiet = true })
			end
		end
		task.delay(0.2, throw, if x >= 1000 then 34 else 18, if x >= 1000 then 0.8 else 0.6)
		if x < 1000 then
			return
		end
		for i = 1, 2 do
			local side = if i == 1 then -1 else 1
			local b = beams[i]
			if not b then
				b = Ui.new("ImageLabel", { Name = "Beam", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 1, Parent = stage }) :: ImageLabel
				local tex = AuraTextures.towerbeam
				if tex and tex.id ~= 0 then
					Pictures.set(b, "Image", tex.id)
				end
				beams[i] = b
			end
			b.Size = UDim2.fromOffset(110, 420)
			b.Position = UDim2.new(0.5, side * 190, 0, 90)
			b.ImageColor3 = color:Lerp(Ui.WHITE, 0.45)
			b.ImageTransparency = 1
			b.Rotation = side * 52
			TweenService:Create(b, TweenInfo.new(0.25), { ImageTransparency = 0.45 }):Play()
			TweenService:Create(b, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { Rotation = side * -24 }):Play()
			task.delay(0.75, function()
				if alive then
					TweenService:Create(b, TweenInfo.new(0.4), { ImageTransparency = 1 }):Play()
				end
			end)
		end
		if x >= 10000 then
			for i = 1, 3 do
				task.delay(0.2 + i * 0.28, throw, 22, 0.7)
			end
		end
	end

	-- The reel slides past the window, slowing down, and stops on the pull; then the big reveal.
	-- got.best (rarer than anything they'd rolled before) is celebrated; any other roll is quiet.
	local function reveal(got: any, quick: boolean)
		local top = got.best == true
		local what = got.kind or "cars"
		local tier = tierById(got.tier, what)
		local shiny = RollOdds.shiny(got.variant)
		local title = (if shiny then shiny.name .. " " else "") .. itemName(what, got.model)
		local spin = if top then BEST_SPIN + BEST_HANG + BEST_TIP else QUIET_SPIN
		if thumb then
			thumb:Destroy()
			thumb = nil
		end
		rarityBg:hide()
		setExtra({})
		oddsLabel.Text = ""
		-- A fresh strip with the pull on its tile; the tiles in the window now stay where they are.
		local items = randomItems(what)
		local from = REST
		if reelKind == "all" then
			for d = -4, 4 do
				local it = reelItems[centre + d]
				if it then
					items[from + d] = it
				end
			end
		end
		items[REEL_WIN] = { id = got.model, tier = tier, look = got, kind = what, mystery = top }
		fillStrip("all", items)
		placeStrip(from)
		reel.Visible = true
		window.Visible = true
		-- The lever (not on every Auto roll), and a riser before a new best.
		if not quick then
			Sfx.roll.pull()
		end
		if top then
			Sfx.roll.riser(spin - 0.2)
		end
		-- It stops a little off the middle of the tile, then settles onto it.
		local to = REEL_WIN + (math.random() - 0.5) * 0.5
		local start = os.clock()
		local last = -1
		while alive and os.clock() - start < spin do
			local now = os.clock() - start
			local t = now / spin
			local at
			if top then
				local run = spin - BEST_HANG - BEST_TIP
				local edge = REEL_WIN - EDGE
				local hang = math.clamp((now - run) / BEST_HANG, 0, 1)
				local tip = math.clamp((now - run - BEST_HANG) / BEST_TIP, 0, 1)
				at = from + (edge - from) * (1 - (1 - math.min(1, now / run)) ^ 3)
				-- (It strains against the edge, harder and harder, then goes.)
				at += math.sin(now * 38) * 0.018 * hang * (1 - tip) + tip * tip * (3 - 2 * tip) * EDGE
				t = math.min(1, now / run) * 0.8 + tip * 0.2
			else
				at = from + (to - from) * (1 - (1 - t) ^ 4)
			end
			placeStrip(at)
			local idx = math.clamp(math.floor(at + 0.5), 1, #items)
			if idx ~= last then
				last = idx
				local it = items[idx]
				nameLabel.Text = if it.mystery then "New best roll!" else itemName(it.kind or what, it.id)
				nameLabel.Position = UDim2.new(0.5, 0, 0, NAME_Y)
				tierLabel.Text = if it.mystery then "" else string.upper(it.tier.name)
				tierLabel.TextColor3 = Color3.fromHex(it.tier.color)
				nameLabel.TextColor3 = Ui.WHITE
				Sfx.roll.tick(1 - t)
			end
			task.wait()
		end
		if not alive then
			if top then
				keepBest(ctx, got)
			end
			return
		end
		centre = REEL_WIN
		placeStrip(REEL_WIN)
		local won = tiles[REEL_WIN]
		if won then
			if not won.frame:FindFirstChildOfClass("UIScale") then
				Ui.centre(won.frame)
			end
			local sc = won.frame:FindFirstChildOfClass("UIScale") or Ui.new("UIScale", { Parent = won.frame })
			sc.Scale = 1.15
			TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		task.wait(if top then 0.3 else 0.12)
		if not alive then
			if top then
				keepBest(ctx, got)
			end
			return
		end
		local color = Color3.fromHex(tier.color)
		-- A new best: the full-screen celebration (Popups/RollShow's garage door, then Popups/PackOpen's
		-- card). Rolling (Auto too) waits until KEEP ROLLING. The menu steps aside for it: its
		-- buttons showed through behind the card (Kegan's phone, 2026-12-28). The stage then has the
		-- pull on it when the menu comes back.
		if top then
			showSheet(false)
			local closed = false
			celebrate(ctx, got, pullArt, "Keep rolling", function()
				closed = true
			end)
			while alive and not closed do
				task.wait(0.1)
			end
			if not alive then
				return
			end
		end
		-- The pull on the stage.
		reel.Visible = false
		window.Visible = false
		tierLabel.Text = (if shiny then `{shiny.icon} {string.upper(shiny.name)}  ` else "") .. string.upper(tier.name) .. (if got.meter == RollOdds.JACKPOT_TIER then "  JACKPOT METER" elseif got.meter == "legendary" then "  GOLD METER" elseif got.pity then "  LUCKY METER" elseif got.bonus then "  BONUS ROLL" else "")
		tierLabel.TextColor3 = if shiny then Color3.fromHex(shiny.color) else color
		nameLabel.Text = title
		nameLabel.Position = UDim2.new(0.5, 0, 0, NAME_Y)
		nameLabel.TextColor3 = color
		if got.x < 2 then
			oddsLabel.Text = `{chanceText(RollOdds.chancesAll(1)[what][tier.id].car)} of rolls`
		else
			oddsLabel.Text = `1 in {RollOdds.short(got.x)}`
		end
		local bits = {}
		if what == "auras" then
			if got.dupe then
				table.insert(bits, { text = `x{got.count or 2}` })
			else
				table.insert(bits, { text = "✨ NEW!" })
			end
		elseif got.dupe then
			if got.coins then
				table.insert(bits, { text = `+{Ui.commas(got.coins)}`, icon = "coin" })
			elseif got.bucks then
				table.insert(bits, { text = `+{Ui.commas(got.bucks)}`, icon = "bucks" })
			else
				table.insert(bits, { text = "Dupe" })
			end
		elseif what == "skins" then
			table.insert(bits, { text = "✨ NEW!" })
		else
			table.insert(bits, { text = "✨ NEW CAR!" })
		end
		-- A car's PI, the number races and the Garage use.
		if what == "cars" then
			local def = Data.carDef(got.model)
			local ok, pi = pcall(function()
				return Data.performance(def, { engine = 0, turbo = 0, tires = 0, weight = 0 })
			end)
			if def and ok and type(pi) == "number" then
				table.insert(bits, { text = `PI {math.floor(pi + 0.5)}`, pill = color, color = Ui.WHITE })
			end
			-- Above the player's level: it races once they reach its Showroom level (shared/Licence).
			local level = (GameStore.useGame.getState() or {}).level
			local need = if Licence.ok(Data, got.model, level) then nil else Licence.need(Data, got.model)
			if need then
				table.insert(bits, { text = `RACE AT LV {need}`, pill = Color3.fromHex("#34508f"), color = Ui.WHITE })
			end
		end
		if got.drop then
			local p = RollOdds.potion(got.drop)
			if p then
				table.insert(bits, { text = `+1 {p.icon}` })
			end
		end
		setExtra(bits)
		local ok, vp = pullArt(got, what, color)
		if ok and vp then
			if vp:IsA("ViewportFrame") then
				vp.BackgroundTransparency = 1
			end
			vp.Parent = carHolder
			thumb = vp
		end
		-- Every pull gets its rarity's background; a shiny shows in its finish's colour.
		rarityBg:show({
			rank = if shiny and RollOdds.rankOf(tier) == "common" then "rare" else RollOdds.rankOf(tier),
			color = if shiny then Color3.fromHex(shiny.color) else color,
			rainbow = string.sub(tier.id, 1, 6) == "divine" or (shiny ~= nil and (shiny.id == "cosmic" or shiny.id == "galaxy")),
		}, true)
		if top then
			if alive then
				showSheet(true)
			end
			return
		end
		arrive(got, what, color)
		-- A soft chime, then on with the next roll.
		Sfx.roll.reveal(if SMALL[RollOdds.rankOf(tier)] then RollOdds.rankOf(tier) else "rare")
		task.wait(if got.x >= 2500 or not got.dupe then QUIET_HOLD_LONG else QUIET_HOLD)
	end

	local fails = 0
	doRoll = function()
		if rolling then
			return
		end
		rolling = true
		setResult(nil)
		-- The view stays wherever the player scrolled it (Kegan, 2026-12-14: with Auto on, every
		-- roll jumped back to the top and he couldn't reach the potions). Never move it here.
		-- The coin counter stays still until the reveal (a duplicate's refund gave the pull away).
		Juice.holdMoney()
		local ok, got = Remote.social("roll", "all", true)
		if not alive then
			rolling = false
			Juice.releaseMoney()
			-- (Closed while it was rolling: a new best is still celebrated.)
			if ok and type(got) == "table" and got.best == true then
				keepBest(ctx, got)
			end
			return
		end
		if ok and type(got) == "table" then
			local came = os.clock()
			fails = 0
			if got.info then
				info = got.info
				draw()
			end
			revealing = got.best == true
			local fine, why = pcall(reveal, got, AutoRoll.on)
			revealing = false
			if not fine then
				warn("Lucky Roll: reveal failed: " .. tostring(why))
			end
			Juice.releaseMoney()
			-- The server takes a roll every ROLL_GAP: a quiet one can be over sooner, and asking
			-- again too early turned Auto off ("slow").
			task.wait(math.max(0, RollOdds.ROLL_GAP + 0.05 - (os.clock() - came)))
		else
			Juice.releaseMoney()
			-- AUTO waits for the next free roll, and tries again after a slow moment; only several
			-- failures in a row are worth a word, and turn it off.
			fails += 1
			if AutoRoll.on and got == "no rolls" then
				fails = 0
			elseif not AutoRoll.on or fails >= 6 then
				setResult(WHY[got] or "That didn't work. Try again.")
				AutoRoll.set(false)
			else
				task.wait(AutoRoll.backoff(fails))
			end
			task.wait(0.3)
		end
		rolling = false
		if alive then
			draw()
		end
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
		draw()
	end

	local function autoLabel()
		local label = autoFace:FindFirstChild("Label") :: TextLabel?
		if alive and label then
			Ui.setText(label, if AutoRoll.on then "AUTO: ON" else "AUTO: OFF")
		end
	end
	-- A new best rolled while the menu was closed: its celebration comes first.
	local function playKept()
		local got = if alive then AutoRoll.take() else nil
		if not got then
			return
		end
		rolling = true
		revealing = true
		Juice.holdMoney()
		local fine, why = pcall(reveal, got, true)
		if not fine then
			warn("Lucky Roll: reveal failed: " .. tostring(why))
		end
		revealing = false
		Juice.releaseMoney()
		rolling = false
		if alive then
			draw()
		end
	end
	local autoing = false
	local function autoLoop()
		if autoing then
			return
		end
		autoing = true
		while alive and AutoRoll.on do
			playKept()
			if AutoRoll.left() == 0 then
				task.wait(0.3)
			else
				doRoll()
				task.wait(0.1)
			end
		end
		autoing = false
		autoLabel()
	end
	autoFace.Activated:Connect(function()
		AutoRoll.set(not AutoRoll.on)
		autoLabel()
		if AutoRoll.on then
			task.spawn(autoLoop)
		end
	end)

	craft = function(id: string)
		local ok, got = Remote.social("rollCraft", id, true)
		if not alive then
			return
		end
		if ok and type(got) == "table" then
			info = got
			draw()
			Sfx.roll.potion()
			Juice.confetti(nil, { count = 30, power = 0.8 })
			setResult(`👼 Heavenly Potion crafted! Drink it for x1,000 luck on your next roll.`, true)
		else
			setResult(if got == "none" then "You need 5 Miracle Potions to craft one" else WHY[got] or "That didn't work. Try again.")
		end
	end

	upgrade = function(what: string)
		local ok, got = Remote.social("rollUpgrade", what, true)
		if not alive then
			return
		end
		if ok and type(got) == "table" then
			info = got
			draw()
			Sfx.roll.potion()
			Juice.confetti(nil, { count = 24, power = 0.7 })
			if what == "dice" then
				local d = RollOdds.DICE[got.dice or 0]
				setResult(`🎲 {if d then d.name else "Lucky Dice"}! Luck is now {times(got.luck.total)}.`, true)
			else
				setResult(`⏱️ A free roll every {got.every or RollOdds.ROLL_EVERY}s now!`, true)
			end
		elseif got == "level" then
			setResult("Reach the level shown to unlock this")
		else
			setResult(WHY[got] or "That didn't work. Try again.")
		end
	end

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
	idleReel()
	task.spawn(function()
		refresh()
		playKept()
		if AutoRoll.on then
			autoLoop()
		end
	end)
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
	Ui.text({ Text = `🎉 {who} pulled a 1 in {RollOdds.short(s.x)} {s.car}{if s.kind == "auras" then " aura" elseif s.kind == "skins" then " skin" else ""}!`, TextSize = 18, TextScaled = true, ZIndex = 51, Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 30), TextColor3 = color, Stroke = 1.5, StrokeColor = Ui.BLACK, Parent = b })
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
Roll.diceArt = diceArt
Roll.stepValue = stepValue

function Roll.hudButton(row: Instance, ctx: any): (any) -> ()
	local slot, face = Ui.hudTile(row, "Roll", Roll.hudOrder, "🎲", function()
		ctx.open("roll")
	end)
	local badge, badgeText = Ui.badge(face)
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
				-- (Nor does their own pull's, before its celebration.)
				while revealing or (AutoRoll.best ~= nil and type(s) == "table" and s.id == Players.LocalPlayer.UserId) do
					task.wait(0.2)
				end
				shout(ctx.gui, s)
			end)
		end
	end)
	-- AUTO on: the key turns green and says so along its foot, and the dice rocks with every roll.
	-- Gold, BEST, while a new best waits for the player to be free (a tap plays it at once).
	local tag = Ui.new("Frame", { Name = "AutoTag", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 7), Size = UDim2.fromOffset(42, 17), BackgroundColor3 = AUTO_GREEN, Visible = false, ZIndex = 4, Parent = face }, { Ui.corner(8.5), Ui.stroke(2, Ui.WHITE) })
	local tagText = Ui.text({ Name = "Text", Text = "AUTO", TextSize = 12, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = tag })
	local function showAuto()
		local best = AutoRoll.best ~= nil
		tag.Visible = AutoRoll.on or best
		tag.BackgroundColor3 = if best then GOLD else AUTO_GREEN
		Ui.setText(tagText, if best then "BEST" else "AUTO")
		tagText.TextColor3 = if best then DARK else Ui.WHITE
		-- (The dice makes room for it.)
		local icon = face:FindFirstChild("Icon")
		if icon and icon:IsA("GuiObject") then
			icon.Position = UDim2.fromOffset(0, if tag.Visible then -5 else 0)
		end
	end
	AutoRoll.onChange(showAuto)
	showAuto()
	AutoRoll.rolled = function(got: any)
		if got.best == true then
			keepBest(ctx, got)
		end
		local icon = face:FindFirstChild("Icon")
		if icon and icon:IsA("GuiObject") and Motion.live() then
			icon.Rotation = -22
			TweenService:Create(icon, TweenInfo.new(0.5, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
		end
	end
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
