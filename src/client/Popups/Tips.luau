--!strict
-- One-time tips after the tutorial, as the web game's Tips (ui/Tips.tsx): the first time a feature
-- matters, one short line on the tutorial's navy card and a small bounce of the thing itself
-- (client/TapCue). "Show me" goes there; "Later" / "Got it" closes it. Seen tips stay seen (kept with the
-- account by client/Prefs). A tip only shows over the plain town: never during the tutorial, over a
-- menu or a pop-up, in edit mode or on a visit, and tips wait 90 seconds after the last one so
-- they never stack up.
--
-- The buttons a tip points at carry the `Tut` attribute the tutorial uses (set in Hud):
-- "gems", "goals", "cars", "shop", "fuel".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local Client = script.Parent.Parent
local Ui = require(Client.Ui)
local Picking = require(Client.Picking)
local TapCue = require(Client.TapCue)
local Remote = require(Client.Remote)
local Placement = require(Client.Placement)
local Prefs = require(Client.Prefs)
local Kit = require(script.Parent.Kit)
local Tutorial = require(script.Parent.Tutorial)
local TownCamera = require(Client.TownCamera) :: any
local Warp = require(script.Parent.Warp) :: any
local Exploring = require(Client.Exploring)
local Emotes = require(Client.Emotes)

local Tips = {}

local CARD_W = 440
local GAP = 90 -- seconds after one tip before the next
-- (Read each time, so the emulator can picture one tip after another.)
Tips.GAP = GAP
Tips.at = nil :: GuiObject?
-- Seconds of plain town, no menu or pop-up, before a tip.
Tips.SETTLE = 20
local lastBusy = 0
local NAVY = { "#2a4370", "#1c2e52" }

export type Tip = { id: string, icon: string, text: string, target: string, when: (any) -> boolean, go: ((any) -> ())?, done: ((any) -> boolean)? }

local function owns(s: any, def: string): boolean
	for _, b in s.buildings or {} do
		if b.def == def then
			return true
		end
	end
	return false
end
-- Whether they own a car they built at Sparkplug Customs (model "cw:<serial>", shared/Workshop).
local function builtCar(s: any): boolean
	for _, c in (s and s.cars) or {} do
		if type(c.model) == "string" and string.sub(c.model, 1, 3) == "cw:" then
			return true
		end
	end
	return false
end
local function stat(s: any, k: string): number
	return (s.stats and s.stats[k]) or 0
end
-- Whether they own a business (the Biz attribute, server/Business view(): owned by kind).
local function ownsBiz(): boolean
	local raw = Players.LocalPlayer:GetAttribute("Biz")
	if type(raw) ~= "string" then
		return false
	end
	local ok, v = pcall(function()
		return game:GetService("HttpService"):JSONDecode(raw)
	end)
	return ok and type(v) == "table" and type(v.owned) == "table" and next(v.owned) ~= nil
end
local function feature(id: string): string
	return data.FEATURES[id] or ""
end

-- The web's TIPS, in order: the first unseen one whose moment has come shows. The Roblox world's
-- own two come first, for new towns only (level 4 or under): driving out of the town view, and
-- the map to the Hub and the Raceway (Velora City joins it once it's found by road).
Tips.TIPS = {
	{ id = "drive", icon = "🚗", text = "Hop in your car and drive round the world!", target = "drive", when = function(s) return (s.level or 1) <= 4 and not TownCamera.isWalking() end, go = function() TownCamera.setWalking(true) end, done = function() return TownCamera.isWalking() end },
	{ id = "warp", icon = "🗺️", text = "Open the map to jump to the Hub and the Raceway.", target = "map", when = function(s) return (s.level or 1) <= 4 and stat(s, "races") >= 1 end, go = function() Warp.map() end, done = function() return Warp.used == true end },
	-- Run your own business (client/Business): the first time they're in Velora City.
	-- (Gone once they have one.)
	{ id = "business", icon = "🌭", text = "Run your own business! Look for FOR LEASE signs round the city.", target = "map", when = function()
		local c = Players.LocalPlayer.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return false
		end
		if ownsBiz() then
			return false
		end
		local Metro = require(ReplicatedStorage.Shared:WaitForChild("Metro")) :: any
		return Metro.inside(root.Position.X, root.Position.Z, 0) == true
	end, go = function(ctx) ctx.open("business") end, done = function() return ownsBiz() end },
	-- Sparkplug Customs (shared/Sparkplug, client/Workshop): from the level its cheapest body
	-- unlocks; Show me warps there. (Gone once they've built a car.)
	{ id = "workshop", icon = "🔧", text = "Build your own car at Sparkplug Customs!", target = "map", when = function(s)
		return (s.level or 1) >= 5 and not builtCar(s)
	end, go = function()
		Warp.go("place:sparkplug", "Sparkplug Customs")
	end, done = function(s) return builtCar(s) end },
	{ id = "emotes", icon = "👋", text = if game:GetService("UserInputService").MouseEnabled then "Click yourself, or press X, to wave, cheer or sit down." else "Tap yourself to wave, cheer or sit down.", target = "", when = function() return TownCamera.isWalking() end, done = function() return Emotes.used end },
	{ id = "gems", icon = "💎", text = "Gems are rare. Use them to skip waits, refill fuel and open Gold crates.", target = "gems", when = function() return true end },
	{ id = "goals", icon = "📋", text = "Not sure what to do next? Goals show the way and pay coins.", target = "goals", when = function(s) return stat(s, "jobs") >= 8 end },
	{ id = "garage", icon = "🔧", text = "Upgrade your car under CARS to win more races.", target = "cars", when = function(s) return stat(s, "races") >= 1 and stat(s, "upgrades") == 0 end, go = function(ctx) ctx.open("garage") end },
	{ id = "taptip", icon = "👆", text = "Tap any badge or icon to see what it does.", target = "cars", when = function(s) return stat(s, "races") >= 1 end, go = function(ctx) ctx.open("garage") end },
	{ id = "fuel", icon = "⛽", text = "Jobs burn fuel. It refills by itself over time.", target = "fuel", when = function(s) return (s.fuel or 0) <= 3 end },
	{ id = "tires", icon = "🛞", text = `Build a Tire Shop: {feature("tires")}.`, target = "shop", when = function(s) return s.level >= 2 and not owns(s, "tires") end, go = function(ctx) ctx.open("shop", "tires") end },
	{ id = "crates", icon = "📦", text = "Crates under CARS hold cars, parts and skins.", target = "cars", when = function() return true end, go = function(ctx) ctx.open("crates") end },
	{ id = "crew", icon = "👥", text = `Build a Crew House: {feature("crew")}.`, target = "shop", when = function(s) return s.level >= 3 and not owns(s, "crew") end, go = function(ctx) ctx.open("shop", "crew") end },
	{ id = "arcade", icon = "🕹️", text = `Build the Arcade: {feature("arcade")}.`, target = "shop", when = function(s) return s.level >= 5 and not owns(s, "arcade") end, go = function(ctx) ctx.open("shop", "arcade") end },
} :: { Tip }

local ctxRef: any = nil

-- Only over the plain town, never over a menu, a pop-up, edit mode, the tutorial, a visit or a
-- secret place (the sewer, the ice cave, the Catacombs: client/Exploring).
function Tips.calm(s: any): boolean
	if s.level == nil or (s.tutorial or 99) < 99 or s.visiting or Exploring.active() then
		return false
	end
	-- Nor at the wheel: "Gems are rare..." landed in the middle of the road mid-drive (Studio
	-- phone check 2026-12-25). It waits till they're out of the car or back over the town.
	if game:GetService("Players").LocalPlayer:GetAttribute("Driving") == true then
		return false
	end
	local ctx = ctxRef
	if not ctx or ctx.panel() ~= nil or ctx.visiting ~= nil then
		return false
	end
	if Placement.active() or Kit.showing() ~= nil or Kit.menuOpen(ctx) or not Kit.hudUp() then
		return false
	end
	if ctx.gui:FindFirstChild("Popup") or ctx.gui:FindFirstChild("FlashWarning") or ctx.gui:FindFirstChild("Tutorial") then
		return false
	end
	-- One card at a time: while the STORY card (Popups/Story) is up, the tip waits its turn. Right
	-- after the tutorial the two landed together and filled the middle of a phone (Studio phone
	-- check 2026-12-25).
	local storyRoot = ctx.gui:FindFirstChild("Root") or ctx.gui
	if storyRoot:FindFirstChild("StoryCard") then
		return false
	end
	return not Picking.active()
end

-- The tip to show next for this town (ignoring the gap), or nil.
function Tips.next(s: any, seen: (string) -> boolean): Tip?
	for _, t in Tips.TIPS do
		if not seen(t.id) and t.when(s) and not (t.done and t.done(s)) then
			return t
		end
	end
	return nil
end

local tip: Tip? = nil
local lastShown = -math.huge
local card: Frame? = nil

-- The tip up now, and what it points at (the emulator presses through these).
function Tips.current(): Tip?
	return tip
end

local function close()
	local t = tip
	if t then
		Prefs.seeTip(t.id)
	end
	lastShown = os.clock()
	tip = nil
	if card then
		card:Destroy()
		card = nil
	end
end
Tips.close = close

local function drawCard(root: GuiObject, t: Tip): Frame
	-- Everything is laid out in the face's own box (0..h) with even padding, so the green button
	-- (its 2px drop, outline and hover grow) and "Later" sit inside the card on every screen.
	local PAD = 12
	local actW = 74
	local leftW = 40
	local btnH = 30
	local laterH = 18
	local actH = if t.go then btnH + 6 + laterH else btnH
	local textW = CARD_W - PAD * 2 - leftW - 10 - actW - 12
	local lines = math.max(1, math.ceil(Ui.textWidth(t.text, 16) * 0.92 / textW))
	local textH = lines * 21
	local h = math.max(leftW, textH, actH + 4) + PAD * 2
	local shadow, face = Ui.shadowed({ Name = "Tip", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -96), Size = UDim2.fromOffset(CARD_W, h), ZIndex = 15, Parent = root }, {
		radius = 16,
		stroke = 3,
		drop = 5,
		dark = 0.3,
		colors = "navy",
	})
	for _, d in shadow:GetDescendants() do
		if d:IsA("UIGradient") then
			d.Color = Ui.seq(NAVY[1], NAVY[2])
		end
	end
	-- A light badge so every tip's emoji (the yellow hand most of all) stands out against it.
	local icon = Ui.new("Frame", { Name = "Icon", Position = UDim2.fromOffset(PAD, (h - leftW) / 2), Size = UDim2.fromOffset(leftW, leftW), BackgroundColor3 = Ui.WHITE, Parent = face }, {
		Ui.round(),
		Ui.gradient("#ffffff", "#cfe3ff"),
		Ui.stroke(2, Ui.LINE, 0.4),
	})
	Ui.text({ Text = t.icon, TextSize = 24, Size = UDim2.fromScale(1, 1), Parent = icon })
	Ui.text({ Name = "Line", Text = t.text, Body = true, Weight = "heavy", TextSize = 16, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(PAD + leftW + 10, (h - textH) / 2), Size = UDim2.fromOffset(textW, textH), Parent = face })
	-- Shifted 1px down to make room for the button's 2px raised face.
	local acts = Ui.new("Frame", { Name = "Actions", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -PAD, 0.5, 1), Size = UDim2.fromOffset(actW, actH), BackgroundTransparency = 1, Parent = face })
	local go = t.go
	if go then
		Ui.buy({ Name = "ShowMe", Size = UDim2.fromOffset(actW, btnH), Parent = acts }, "Show me", "green", function()
			close()
			go(ctxRef)
		end, 14)
		local later = Ui.new("TextButton", { Name = "Later", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(actW, laterH), Parent = acts })
		Ui.text({ Text = "Later", Body = true, Weight = "heavy", TextSize = 13, TextColor3 = Color3.fromHex("#b0bec5"), Size = UDim2.fromScale(1, 1), Parent = later })
		Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.fromOffset(28, 1), BackgroundColor3 = Color3.fromHex("#b0bec5"), BorderSizePixel = 0, Parent = later })
		later.Activated:Connect(close)
	else
		Ui.buy({ Name = "GotIt", Size = UDim2.fromOffset(actW, btnH), Parent = acts }, "Got it", "green", close, 14)
	end
	for _, d in shadow:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = 15
		end
	end
	shadow.ZIndex = 15
	return shadow
end

-- The button the tip points at, shown on screen. The one found stays the one while it's still there
-- and showing; the whole screen is only looked through a few times a second, never every frame.
local SCAN = 0.2
local lookFor: (name: string) -> GuiObject?
local lastName, lastFound, lookedAt = "", nil :: GuiObject?, -math.huge
local function targetOf(name: string): GuiObject?
	local now = os.clock()
	if name ~= lastName or now - lookedAt >= SCAN then
		lastName, lookedAt = name, now
		lastFound = lookFor(name)
	end
	-- (Guarded, as the preview tools throw on touching a destroyed piece.)
	local found = lastFound
	local ok, up = pcall(function()
		return found ~= nil and found.Parent ~= nil
	end)
	return if ok and up then found else nil
end

lookFor = function(name: string): GuiObject?
	local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if not pg or not ctxRef then
		return nil
	end
	for _, d in ctxRef.gui:GetDescendants() do
		if d:GetAttribute("Tut") == name and d:IsA("GuiObject") and d.AbsoluteSize.X > 0 then
			local p: Instance? = d
			local visible = true
			while p and p ~= ctxRef.gui do
				if p:IsA("GuiObject") and not p.Visible then
					visible = false
					break
				end
				p = p.Parent
			end
			if visible then
				return d
			end
		end
	end
	return nil
end

function Tips.start(ctx: any)
	ctxRef = ctx
	local root: GuiObject = ctx.gui
	local bounce = TapCue.bouncer()
	local function pick()
		if tip or not Prefs.loaded then
			return
		end
		local s = store.useGame.getState()
		-- A breather after a menu or pop-up closes too: a new player's Daily Rewards, Daily Spin and
		-- first tip came one straight after another (new-player tour, 2026-12-26).
		if not Tips.calm(s) then
			lastBusy = os.clock()
			return
		end
		if os.clock() - lastShown < Tips.GAP or os.clock() - lastBusy < Tips.SETTLE then
			return
		end
		local t = Tips.next(s, Prefs.seen)
		if not t then
			return
		end
		lastShown = os.clock()
		tip = t
	end
	Tips.pick = pick
	-- The card keeps clear of a phone's SPRINT and jump buttons (client/GetIn placeFoot): it slides
	-- left from the middle, or failing that up over them (Kegan, 2026-12-21: SPRINT sat on a tip).
	local function keepClear(c: Frame)
		local scale = root:FindFirstChildOfClass("UIScale")
		local s = if scale then math.max(scale.Scale, 0.1) else 1
		local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
		local rects = {}
		local function add(g: Instance?)
			if g and g:IsA("GuiObject") and g.Visible and g.AbsoluteSize.X > 0 then
				local sg = g:FindFirstAncestorWhichIsA("ScreenGui")
				if sg and sg.Enabled then
					table.insert(rects, { g.AbsolutePosition, g.AbsolutePosition + g.AbsoluteSize })
				end
			end
		end
		local gi = pg and pg:FindFirstChild("GetIn")
		add(gi and gi:FindFirstChild("Boost"))
		local tg = pg and pg:FindFirstChild("TouchGui")
		local tf = tg and tg:FindFirstChild("TouchControlFrame")
		add(tf and tf:FindFirstChild("JumpButton"))
		local gap = 12
		-- Where it rests (centred, 96 up), on screen.
		local at = root.AbsolutePosition
		local size = c.AbsoluteSize
		local x0 = at.X + root.AbsoluteSize.X / 2 - size.X / 2
		local y1 = at.Y + root.AbsoluteSize.Y - 96 * s
		local y0 = y1 - size.Y
		local dx, dy = 0, 0
		for _, r in rects do
			local a, b = r[1], r[2]
			if a.Y - gap < y1 and b.Y + gap > y0 and a.X - gap < x0 + size.X + dx and b.X + gap > x0 + dx then
				dx = math.min(dx, a.X - gap - (x0 + size.X))
			end
		end
		if x0 + dx < at.X + 10 * s then
			-- No room beside them: over them instead.
			dx = 0
			for _, r in rects do
				local a, b = r[1], r[2]
				if a.X - gap < x0 + size.X and b.X + gap > x0 then
					dy = math.min(dy, a.Y - gap - y1)
				end
			end
		end
		local want = UDim2.new(0.5, math.floor(dx / s + 0.5), 1, -96 + math.floor(dy / s + 0.5))
		if c.Position ~= want then
			c.Position = want
		end
	end
	-- (Previews: a tip card up now, kept clear of the movement buttons.)
	Tips._preview = function(text: string?): Frame?
		if card then
			card:Destroy()
			card = nil
		end
		if text then
			card = drawCard(root, { id = "preview", icon = "⛽", text = text, target = "", when = function()
				return true
			end })
		end
		return card
	end
	Tips._keepClear = function()
		if card and card.Parent then
			keepClear(card)
		end
	end
	-- Every frame: the card shows only while the town is calm, and the target bounces.
	local function frame()
		local s = store.useGame.getState()
		-- A tip for something they've just done on their own goes (it stayed up while they drove,
		-- or after they'd warped: laptop play-through 2026-12-21).
		do
			local cur = tip
			if cur and cur.done and cur.done(s) then
				close()
			end
		end
		local t = tip
		local show = t ~= nil and Tips.calm(s)
		-- (Drawn again if something cleared it off the screen meanwhile.)
		if show and t and (not card or not card.Parent) then
			card = drawCard(root, t)
		elseif not show and card then
			card:Destroy()
			card = nil
		end
		if card and card.Parent then
			keepClear(card)
		end
		-- (Tips.at: what it points at now, for the emulator's walk.)
		Tips.at = if show and t then targetOf(t.target) else nil
		bounce(Tips.at, os.clock())
	end
	Tips.frame = frame
	RunService:BindToRenderStep("Tips", Enum.RenderPriority.Last.Value - 1, frame)
	Remote.changed:Connect(function()
		task.defer(pick)
	end)
	while true do
		task.wait(4)
		pick()
	end
end

return Tips
