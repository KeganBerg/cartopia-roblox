--!strict
-- The heads-up display, laid out like the web game's Hud and BottomBar (ui/Hud.tsx, Menus.tsx):
-- the speedometer level gauge (it's also the Menu button) and the coin, gem and parts pills top
-- left; the town name, MY CARS and the goal tracker top middle; fuel, trophies and sound top
-- right; SHOP, CARS, SOCIAL, CHAT and EDIT bottom left, RACE bottom right, with Goals and Collect
-- All docked above it. While visiting someone's town the bottom bar steps aside for the visit
-- banner (Popups/Visit), as on the web. Also shows toasts and the menus (one at a time), including the ones the server opens.
--
-- Built once. The refresh only changes text, sizes and colours that changed; it never makes
-- instances.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local TownFuel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TownFuel")) :: any
local Remote = require(script.Parent.Remote)
local LiveDuels = require(script.Parent.LiveDuels)
local CrewInvites = require(script.Parent.CrewInvites)
local Exploring = require(script.Parent.Exploring)
local Sfx = require(script.Parent.Sounds.Sfx)
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local RaceLock = require(script.Parent.RaceLock)
local Icons = require(script.Parent.Icons)
local Arc = require(script.Parent.Arc)
local IconImages = require(ReplicatedStorage.Shared.IconImages) :: any
local Pictures = require(ReplicatedStorage.Shared.Pictures)
local Shop = require(script.Parent.Shop)
local Cars = require(script.Parent.Cars)
local Goals = require(script.Parent.Goals)
local Fly = require(script.Parent.Fly)
local Juice = require(script.Parent.Juice)
local Guide = require(script.Parent.Guide)
local Rescue = require(script.Parent.Rescue)
local Menu = require(script.Parent.Menu)
local Upgrade = require(script.Parent.Upgrade)
local Placement = require(script.Parent.Placement)
local TownCamera = require(script.Parent.TownCamera)
local Jobs = require(script.Parent.Jobs)
local RaceMenu = require(script.Parent.RaceMenu)
local Bank = require(script.Parent.Bank)
local TapTip = require(script.Parent.TapTip)
local ShotMode = require(script.Parent.ShotMode)
local GetIn = require(script.Parent.GetIn) :: any
local Picking = require(script.Parent.Picking)
local MenuTouch = require(script.Parent.MenuTouch)
local Notices = require(script.Parent.Notices)
local KeyGroups = require(script.Parent.KeyGroups)
local Tutorial = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Tutorial")) :: any

local Hud = {}
-- Opens a menu by the web's panel name, as the HUD's buttons do (set once the HUD has started).
Hud.open = nil :: ((name: string, arg: any?) -> ())?
-- Closes whatever menu is open (tools/studio/MenuAudit steps through the menus with these two).
Hud.close = nil :: (() -> ())?
-- A toast from anywhere (client/HomeView, client/HomeFurnish), once the HUD is up.
Hud.toast = nil :: ((text: string) -> ())?

-- More menus (client/Panels/*.luau), by the web game's panel name: each module has `id` and
-- `open(ctx, arg)` returning the menu's overlay. And pop-ups (client/Popups/*.luau): each
-- module's `start(ctx)` runs once the HUD is up, to watch for what it shows.
local PANELS: { [string]: any } = {}
local POPUPS: { any } = {}
for _, pair in { { "Panels", PANELS }, { "Popups", POPUPS } } do
	local folder = script.Parent:FindFirstChild(pair[1])
	if folder then
		local kids = folder:GetChildren()
		table.sort(kids, function(a, b)
			return a.Name < b.Name
		end)
		for _, m in kids do
			if m:IsA("ModuleScript") then
				local mod = (require :: any)(m)
				if pair[1] == "Panels" then
					PANELS[mod.id] = mod
				else
					table.insert(POPUPS, mod)
				end
			end
		end
	end
end

local LINE = Ui.LINE
local REF_W, REF_H = 1280, 800

local function now(): number
	return workspace:GetServerTimeNow() * 1000
end

-- A pill's width from its words, set by hand: an AutomaticSize pill whose face and gloss are
-- sized by scale grew far wider than its words on real Roblox (MY CARS and trophies stretched).
-- fixed: everything in the row but the words (padding, icons, gaps); minW: the narrowest it gets.
local refit: { [TextLabel]: () -> () } = {}
local function fitPill(shadow: GuiObject, row: GuiObject, label: TextLabel, fixed: number, minW: number?)
	local function apply()
		-- A little slack so the words never touch the + or the edge.
		local tw = math.ceil(Ui.textWidth(label.Text, label.TextSize) * 1.06) + 6
		local w = math.max(minW or 0, fixed + tw)
		label.AutomaticSize = Enum.AutomaticSize.None
		-- The words take all the room the pill has, so a short number in a pill held at its
		-- minimum width sits centred between the icon and the +, and the + stays at the end
		-- (Kegan, 2026-12-11: parts "57" sat off to the left).
		label.Size = UDim2.fromOffset(w - fixed, label.Size.Y.Offset)
		shadow.AutomaticSize = Enum.AutomaticSize.None
		shadow.Size = UDim2.fromOffset(w, shadow.Size.Y.Offset)
		row.AutomaticSize = Enum.AutomaticSize.None
		row.Size = UDim2.fromOffset(w, row.Size.Y.Offset)
	end
	apply()
	refit[label] = apply
	label:GetPropertyChangedSignal("Text"):Connect(apply)
end
-- Sets a fitted pill's words and resizes it straight away.
local function setPill(label: TextLabel, text: string)
	Ui.setText(label, text)
	local f = refit[label]
	if f then
		f()
	end
end

-- The most the HUD grows on a big screen (1 = the web's 1280x800 layout at its own size).
local MAX_SCALE = 1.3

function Hud.start()
	-- Roblox's own player list sat over the top-right HUD (trophies, codes, sound) on computers;
	-- the game has its own players list and leaderboards under Social.
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	local gui: ScreenGui = Ui.new("ScreenGui", {
		Name = "Cartopia",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	-- Everything sits in one frame laid out at the web's 1280x800 and scaled to fit the screen:
	-- phones see the same screen, smaller (never bigger than on the web).
	-- Every button on the screen presses, hovers and taps, as on the web (UIMotion).
	Motion.bindAll(gui)
	local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(REF_W, REF_H), Parent = gui })
	local scale = Ui.new("UIScale", { Scale = 1, Parent = root })
	-- Before they've picked a plot (Popups/Claim, drawn under the HUD) the picker is the only
	-- thing on screen: no counters, keys, goal cards or event pills over Pick Your Spot. All of
	-- it comes back the moment their town is built.
	local function showForPlot()
		root.Visible = not Picking.active()
	end
	Picking.changed(showForPlot)
	showForPlot()
	local left = Ui.new("Frame", { Name = "Left", Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(250, 120), BackgroundTransparency = 1, Parent = root })
	local function fit()
		-- The screen the GUI is drawn on, which can be smaller than the camera's view (safe
		-- areas, window edges): sized from the camera alone, wide menus ran off the right edge.
		local cam = workspace.CurrentCamera
		local view = gui.AbsoluteSize
		if (view.X < 2 or view.Y < 2) and cam then
			view = cam.ViewportSize
		end
		if view.X < 2 or view.Y < 2 then
			view = Vector2.new(REF_W, REF_H)
		end
		-- Phones stop at 0.66 (was 0.55): taps and words stay big enough; menus fit the rest.
		-- Big screens grow up to 1.3: held at the web's size the HUD looked tiny on a 1080p
		-- laptop (new-player run, 2026-12-21). The root never drops below 1280x800 either way.
		local s = math.clamp(math.min(view.X / REF_W, view.Y / REF_H), 0.66, MAX_SCALE)
		scale.Scale = s
		-- (Up to the next whole unit: an offset drops its fraction, and a pale line of the world showed
		-- down the right edge beside every menu's dim.)
		root.Size = UDim2.fromOffset(math.ceil(view.X / s - 0.001), math.ceil(view.Y / s - 0.001))
		-- Roblox's own buttons (menu, chat) sit in the top bar's left end: start below them there.
		local _, top = Ui.topbarInset()
		left.Position = UDim2.fromOffset(10, 10 + (if top > 0 then top / s - 4 else 0))
	end
	fit()
	-- Sharp words and shadows at a phone's scale (Ui.crisp).
	Ui.crisp(root, scale)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(fit)

	-- Toasts, under the town name (the web's .toasts at top: 120px).
	local toasts = Ui.new("Frame", { Name = "Toasts", ZIndex = 30, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 120), Size = UDim2.fromOffset(700, 200), BackgroundTransparency = 1, Parent = root }, {
		Ui.new("UIListLayout", { Padding = UDim.new(0, 12), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	-- At most three at once, newest at the bottom: quick collects round the town used to stack a
	-- tall pile of toasts down the middle of the screen. The same words twice only restart the one.
	local function toastTop(): number
		local stackBottom = root:GetAttribute("StackBottom")
		-- (Right under the stack, whatever's in it: up at the top line when it's empty.)
		return if type(stackBottom) == "number" then stackBottom else 120
	end
	-- Toasts already up move with the stack (a quest card showing up under them).
	root:GetAttributeChangedSignal("StackBottom"):Connect(function()
		if toasts.AnchorPoint.Y == 0 then
			toasts.Position = UDim2.new(0.5, 0, 0, toastTop())
		end
	end)
	-- One toast at a time (client/Notices: the one spot for what comes up by itself, and its
	-- queue): three at once, plus the stack's cards, piled down the screen and hid the game
	-- (Kegan, 2026-12-26). shown: the toasts drawn and not yet gone (a reply can be leaving as the
	-- next comes in).
	local toastN = 0
	local shown: { { frame: Frame, text: string, n: number, at: number } } = {}
	local toast: (string) -> ()
	local function covered(): boolean
		-- (Daily Rewards and the Advent Calendar keep their big button at the foot, where a menu's
		-- toasts go: a street racer's news sat over CLAIM, Studio phone check 2026-12-25. Toasts
		-- wait for them as for a pop-up.)
		local menu = root:GetAttribute("MenuName")
		if menu == "login" or menu == "advent" then
			return true
		end
		return root:FindFirstChild("Panel") ~= nil or MenuTouch.open()
	end
	-- What the player did last (a tap, a click, a key): news within a moment of it is the answer to
	-- it (bought, not enough coins, a building levelled), shown at once, also over an open menu.
	-- (Fields, not locals: this function is at Luau's limit of locals.)
	Hud.lastInput = 0
	Hud.opening = nil :: string?
	UserInputService.InputBegan:Connect(function(input: InputObject)
		-- (Keys held down to drive don't count: the drive's news still queues.)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonA then
			Hud.lastInput = os.clock()
		end
	end)
	function Hud.isReply(): boolean
		return os.clock() - Hud.lastInput <= 2.5
	end
	-- Under the town name, or along the bottom while a menu is open: at the top they covered the
	-- menu's title ("Pizza Place is now Level 2!" over the upgrade sheet's name). Along the bottom
	-- they sit over the SHOP/CARS/EDIT/STORE bar when it shows, and they move back up the moment
	-- the menu closes (Studio test 2026-12-24: a toast from inside a menu stayed down at the bottom
	-- over the bar as it came back).
	-- (A field, not a local: this function is at Luau's limit of locals.)
	function Hud.placeToasts()
		-- (The world map's a menu too: at the top they covered its title.)
		local menuOpen = root:FindFirstChild("Panel") ~= nil or root:FindFirstChild("WorldMap") ~= nil
		local layout = toasts:FindFirstChildOfClass("UIListLayout")
		local low = -18
		local b = root:FindFirstChild("BottomBar")
		if menuOpen and b and b:IsA("GuiObject") and b.Visible then
			-- (Its top, and the gap the toasts keep from the screen's foot, over it.)
			low = b.Position.Y.Offset - b.AnchorPoint.Y * b.Size.Y.Offset - 18
		end
		toasts.AnchorPoint = Vector2.new(0.5, if menuOpen then 1 else 0)
		-- (Below the top-centre stack when cards are up there: client/RacewayHud.layout.)
		toasts.Position = if menuOpen then UDim2.new(0.5, 0, 1, low) else UDim2.new(0.5, 0, 0, toastTop())
		if layout then
			layout.VerticalAlignment = if menuOpen then Enum.VerticalAlignment.Bottom else Enum.VerticalAlignment.Top
		end
	end
	root.ChildAdded:Connect(function(c: Instance)
		if c.Name == "Panel" or c.Name == "WorldMap" then
			-- News already up goes as the menu opens, rather than sliding down over its foot (a
			-- menu's own answer from the tap that opened it stays).
			for i = #shown, 1, -1 do
				local e = shown[i]
				-- (Daily Rewards and Advent open by themselves with their button at the foot: nothing
				-- stays for those, however new.)
				if os.clock() - e.at > 0.6 or Hud.opening == "login" or Hud.opening == "advent" then
					if e.frame.Parent then
						Motion.out(e.frame)
					end
					table.remove(shown, i)
				end
			end
			task.defer(Hud.placeToasts)
			-- (Back up under the stack once it's gone.)
			c.AncestryChanged:Connect(function()
				if c.Parent ~= root then
					task.defer(Hud.placeToasts)
				end
			end)
		elseif c.Name == "Popup" or c.Name == "FlashWarning" then
			-- (A pop-up opening by itself, like the Daily Spin: what's up goes, the rest waits for it.)
			for i = #shown, 1, -1 do
				if shown[i].frame.Parent then
					Motion.out(shown[i].frame)
				end
				table.remove(shown, i)
			end
		elseif c.Name == "BottomBar" and c:IsA("GuiObject") then
			c:GetPropertyChangedSignal("Visible"):Connect(Hud.placeToasts)
		end
	end)
	-- Draws one toast now (the spot's toast, or a reply) and sends any other away first.
	function Hud.drawToast(text: string): Frame?
		toastN += 1
		local n = toastN
		for i = #shown, 1, -1 do
			local e = shown[i]
			if e.frame.Parent then
				Motion.out(e.frame)
			end
			table.remove(shown, i)
		end
		Hud.placeToasts()
		Ui.inHud = true
		local ok, t = pcall(Ui.toast, toasts, text, n)
		Ui.inHud = false
		if not ok then
			warn(t)
			return nil
		end
		table.insert(shown, { frame = t, text = text, n = n, at = os.clock() })
		return t
	end
	Notices.drawToast = Hud.drawToast
	Notices.dropToast = function(f: GuiObject)
		for i, e in shown do
			if e.frame == f then
				table.remove(shown, i)
				break
			end
		end
		if f.Parent then
			Motion.out(f)
		end
	end
	Notices.covered = covered
	Notices.gui = gui
	Notices.tutorial = function(): boolean
		return (store.useGame.getState().tutorial or 99) < 99
	end
	Notices.start()
	function toast(text: string)
		-- No "·" separators on screen (Kegan's rule): the web store's toasts use them ("4 collected · +320 coins").
		text = (string.gsub(text, " · ", ", "))
		-- The game's one-time "Tip: ..." lines wait their turn after everything else, and for the
		-- tutorial to end: the busy-shop tip landed beside the tutorial's own card, two
		-- instructions at once (phone play-through 2026-12-25).
		if string.sub(text, 1, 4) == "Tip:" then
			Notices.toast(text, "tip")
			return
		end
		-- The answer to a tap: at once (the toast in the spot makes way), over a menu too, but not
		-- over a pop-up's foot button (Daily Rewards' CLAIM: those wait like news).
		local menu = root:GetAttribute("MenuName")
		local popup = root:FindFirstChild("Panel") == nil and MenuTouch.open()
		if Hud.isReply() and menu ~= "login" and menu ~= "advent" and not popup then
			Notices.now()
			local t = Hud.drawToast(text)
			if t then
				local f = t
				task.delay(3.2, function()
					Notices.dropToast(f)
				end)
			end
			return
		end
		Notices.toast(text)
	end
	-- One menu at a time. Closing drops the menu away (Motion.panelOut); opening another in its
	-- place swaps them at once.
	local open: Instance? = nil
	local current: string? = nil -- its name (the web's s.panel), for the tutorial
	-- (Set further down: HUD groups under an open menu's sheet step aside.)
	local coverHud: () -> () = function() end
	-- HUD groups an open menu's sheet reaches over, hidden until it closes (coverHud below), and
	-- what each would be meanwhile by the HUD's own rules (shown again as that on close).
	local underMenu: { [GuiObject]: boolean } = {}
	local wanted: { [GuiObject]: boolean } = {}
	local function setShown(g: GuiObject, want: boolean)
		if underMenu[g] then
			wanted[g] = want
		elseif g.Visible ~= want then
			g.Visible = want
		end
	end
	local function wants(g: GuiObject): boolean
		if underMenu[g] then
			return wanted[g] ~= false
		end
		return g.Visible
	end
	local function close(instant: boolean?)
		current = nil
		root:SetAttribute("MenuName", nil)
		if open then
			local o = open
			open = nil
			Motion.panelOut(o, instant)
		end
		coverHud()
	end

	local openPanel: (string, any?) -> ()
	local goalDot: any = nil -- the goal tracker's red dot (Guide.goalDot)
	local ctx = {
		-- The town being visited (Popups/Visit sets it): { townName, ... }, or nil at home.
		visiting = nil :: any,
		gui = root,
		close = function()
			close()
		end,
		-- (For previews: tools/emulate/clicks.luau OVERLAPS=1 runs the menu cover by hand.)
		coverHud = function()
			coverHud()
		end,
		toast = toast,
		-- (Where the toasts go now: the emulator calls it, as its Panel removals don't signal.)
		placeToasts = function()
			Hud.placeToasts()
		end,
		open = function(name: string, arg: any?)
			openPanel(name, arg)
		end,
		-- The HUD counter a collected reward flies into (set once the counters are made).
		flyTarget = (nil :: any) :: (string) -> GuiObject?,
		-- The right-hand column: a tile holder joins it with ctx.column(frame, order, height?).
		column = (nil :: any) :: (GuiObject, number, number?) -> (),
		tile = 56,
		-- The menu open now, by the web's panel name (nil over the plain town).
		panel = function(): string?
			return if open and open.Parent then current else nil
		end,
	}

	-- Other screens open menus too (the town squares' Crate Carousel, client/TownSquare).
	Hud.open = ctx.open
	Hud.close = ctx.close
	Hud.toast = toast
	-- News toasts other modules drop straight into Toasts wait while any menu or pop-up is up
	-- (they're the town's and world's news, not the menu's answers), then show as ours.
	-- Toasts other modules drop straight into Toasts (a tourist bus, a secret's checkpoint) go
	-- the same way: the spot and its queue, or at once as the answer to a tap.
	Ui.newsToast = function(text: string): boolean
		toast(text)
		return true
	end

	-- ── Top left: the speedometer (Menu button) and the counters ──────────────────────────────
	local speedo = Ui.new("TextButton", { Name = "Speedo", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromOffset(88, 100), Parent = left })
	Ui.new("Frame", { Name = "Dial", Position = UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(82, 82), BackgroundColor3 = Color3.fromHex("#1b1f24"), Parent = speedo }, { Ui.round(), Ui.stroke(3) })
	-- The arc: one smooth band, green up to the needle (Kegan, 2026-12-13: the dots were
	-- "terrible"). client/Arc draws it from soft-edged bars so it stays smooth on Roblox.
	-- Kegan, 2026-12-14: it must be "one solid curved green line". Once uploaded, the band is one
	-- whole picture (IconImages.dial, tools/icons/build.mjs): a full arc tinted grey for the track
	-- and, over it, the frame filled to the XP, tinted green. Until then the soft bars stand in.
	local dialTrack: ImageLabel?, dialFill: ImageLabel?
	local arc
	if IconImages.dial and IconImages.dial ~= 0 then
		local function band(name: string, color: Color3, z: number): ImageLabel
			local img = Ui.new("ImageLabel", {
				Name = name,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(4, 4),
				Size = UDim2.fromOffset(80, 80),
				ImageRectSize = Vector2.new(IconImages.dialSize, IconImages.dialSize),
				ImageColor3 = color,
				ZIndex = z,
				Parent = speedo,
			}) :: ImageLabel
			img:SetAttribute("Key", "icons:dial")
			Pictures.set(img, "Image", IconImages.dial)
			return img
		end
		dialTrack = band("DialTrack", Color3.fromHex("#37474f"), 1)
		dialFill = band("DialFill", Color3.fromHex("#76ff03"), 1)
	else
		arc = Arc.new({ parent = speedo, center = UDim2.fromOffset(44, 44), radius = 33, thickness = 8, from = -210, to = 30, step = 3 })
	end
	-- Shows frame f of the dial picture in img (0 hides it).
	local function dialFrame(img: ImageLabel, f: number)
		img.Visible = f > 0
		local i = math.max(f, 1) - 1
		local cell, off = IconImages.dialCell, IconImages.dialOffset
		img.ImageRectOffset = Vector2.new(off + (i % IconImages.dialCols) * cell, off + (i // IconImages.dialCols) * cell)
	end
	if dialTrack then
		dialFrame(dialTrack, IconImages.dialFrames)
	end
	local needle = Ui.new("Frame", { Name = "Needle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(44, 44), Size = UDim2.fromOffset(56, 3), BackgroundTransparency = 1, Rotation = -210, Parent = speedo })
	Ui.new("Frame", { Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = Color3.fromHex("#ff1744"), BorderSizePixel = 0, Parent = needle }, { Ui.round() })
	Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(44, 44), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = Color3.fromHex("#eceff1"), BorderSizePixel = 0, Parent = speedo }, { Ui.round() })
	local levelText = Ui.text({ Name = "Level", Text = "1", TextSize = 20, Position = UDim2.fromOffset(0, 59), Size = UDim2.fromOffset(88, 20), Parent = speedo })
	local xpBox = Ui.new("Frame", { Name = "Xp", Position = UDim2.fromOffset(6, 85), Size = UDim2.fromOffset(76, 17), BackgroundColor3 = Ui.WHITE, Parent = speedo }, {
		Ui.corner(5),
		Ui.stroke(2),
		Ui.gradient(Ui.COLORS.navy[1], Ui.COLORS.navy[2]),
	})
	local xpText = Ui.text({ Text = "0 XP", TextSize = 12, Size = UDim2.fromScale(1, 1), Parent = xpBox })
	-- The ≡ badge sits in the corner beside the dial's curve, clear of its rim, and opens the
	-- menu itself, being outside the speedometer's own tap area.
	local _, menuFace = Ui.shadowed({ Name = "MenuBadge", Position = UDim2.fromOffset(83, 2), Size = UDim2.fromOffset(24, 24), Parent = speedo }, { radius = 12, stroke = 2.5, drop = 2, colors = "menu", class = "TextButton" })
	Ui.onTap(menuFace :: any, function()
		openPanel("account")
	end)
	Icons.draw("menu", menuFace, 16, LINE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	Ui.onTap(speedo, function()
		openPanel("account")
	end)

	-- (10 clear of the ≡ badge's right edge, the HUD's gap: at 116 the coin pill almost touched it.
	-- Kegan, 2026-12-21.)
	local pills = Ui.new("Frame", { Name = "Pills", Position = UDim2.fromOffset(123, 4), Size = UDim2.fromOffset(150, 120), BackgroundTransparency = 1, Parent = left }, {
		Ui.new("UIListLayout", { Padding = UDim.new(0, 9), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	-- A counter pill: icon, the number, and the green + (all of it opens "how to get more").
	local function counter(order: number, icon: string, onClick: () -> ()): TextLabel
		local shadow, face = Ui.pill({ Size = UDim2.fromOffset(115, 30), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order, Parent = pills })
		local row = Ui.new("TextButton", {
			Name = "Row",
			Text = "",
			AutoButtonColor = false,
			ZIndex = 2,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, -3),
			Size = UDim2.fromOffset(0, 30),
			AutomaticSize = Enum.AutomaticSize.X,
			Parent = shadow,
		}, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
			-- The coin (gem, part) sits inside the pill's left end, a little smaller than the pill
			-- (Kegan: the big ones spilled out and crowded the next pill).
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 5) }),
		})
		local _ = face
		Icons.picture(icon, row, 24).LayoutOrder = 1
		local value = Ui.text({ Name = "Value", Text = "0", TextSize = 19, Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2, Stroke = 1.5, StrokeColor = Ui.LINE, Shadow = 2, Parent = row })
		local plusSlot = Ui.new("Frame", { Size = UDim2.fromOffset(22, 20), BackgroundTransparency = 1, LayoutOrder = 3, Parent = row })
		local plus = Ui.new("Frame", { Position = UDim2.fromOffset(4, 2), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Ui.WHITE, Parent = plusSlot }, {
			Ui.corner(6),
			Ui.stroke(1.5, Color3.fromHex("#1d5a20"), 0.15),
			Ui.gradient(Ui.COLORS.plus[1], Ui.COLORS.plus[2]),
		})
		-- The web's inset highlight along the top (theme.css .plus box-shadow).
		Ui.new("Frame", { Position = UDim2.fromOffset(3, 1), Size = UDim2.new(1, -6, 0, 1.5), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.55, BorderSizePixel = 0, Parent = plus }, { Ui.round() })
		Icons.draw("plus", plus, 12, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		Ui.onTap(row, onClick)
		-- 4 + icon 24 + 5 + words + 5 + plus 22 + 5. (The + is 7 from the end, as from the top and
		-- bottom: at 12 the coin hugged its end and the + didn't.)
		fitPill(shadow, row, value, 65, 110)
		return value
	end
	local coins = counter(1, "coin", function()
		openPanel("need", { res = "coins", missing = 0 })
	end)
	-- Gems open the Store's gems tab after the tutorial, else how to earn them.
	local gems = counter(2, "bucks", function()
		-- (The Store's gem packs once the tutorial is done, as the STORE button: not only with a
		-- Crew House, or players never found how to buy gems.)
		if (store.useGame.getState().tutorial or 0) >= 99 then
			openPanel("bank")
		else
			openPanel("need", { res = "bucks", missing = 0 })
		end
	end)
	local parts = counter(3, "parts", function()
		openPanel("need", { res = "parts", missing = 0 })
	end)
	-- What a one-time tip pulses (client/Popups/Tips), as the tutorial's pulse finds its buttons.
	;(gems.Parent :: Instance):SetAttribute("Tut", "gems")
	-- Held, the speedometer says what it is (client/TapTip); the line follows the XP.
	TapTip.hold(speedo, "Menu")
	-- Where collected rewards fly to (Fly.from): the counters, and the XP box for XP.
	-- (Each lands on its counter's own icon, not the middle of the pill.)
	local function iconOf(value: TextLabel): GuiObject
		return ((value.Parent :: Instance):FindFirstChild("Icon") or value.Parent) :: GuiObject
	end
	local flyTo: { [string]: GuiObject } = { coins = iconOf(coins), bucks = iconOf(gems), parts = iconOf(parts), xp = xpBox }
	local juicePills = {
		coins = { pill = (coins.Parent :: any).Parent :: GuiObject, label = coins :: GuiObject },
		bucks = { pill = (gems.Parent :: any).Parent :: GuiObject, label = gems :: GuiObject },
		parts = { pill = (parts.Parent :: any).Parent :: GuiObject, label = parts :: GuiObject },
	}
	ctx.flyTarget = function(res: string): GuiObject?
		return flyTo[res]
	end

	-- ── Top middle: town name, MY CARS, the goal tracker ──────────────────────────────────────
	local center = Ui.new("Frame", { Name = "Center", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(420, 120), BackgroundTransparency = 1, Parent = root }, {
		Ui.new("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 0) }),
	})
	local townName = Ui.text({ Name = "TownName", Text = "My Town", TextSize = 28, Size = UDim2.fromOffset(420, 34), Stroke = 1.5, Shadow = 4, LayoutOrder = 1, Parent = center })
	Ui.new("Frame", { Name = "TownGap", Size = UDim2.fromOffset(1, 4), BackgroundTransparency = 1, LayoutOrder = 2, Parent = center })
	local carsShadow = Ui.pill({ Name = "MyCars", Size = UDim2.fromOffset(0, 29), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 3, Parent = center })
	local carsRow = Ui.new("TextButton", { Name = "Row", Text = "", AutoButtonColor = false, ZIndex = 2, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, -3), Size = UDim2.fromOffset(0, 29), AutomaticSize = Enum.AutomaticSize.X, Parent = carsShadow }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }),
	})
	Icons.draw("car", carsRow, 18, Ui.WHITE, Color3.fromHex("#2a4370")).LayoutOrder = 1
	local carsText = Ui.text({ Text = "MY CARS: 0", TextSize = 16, Size = UDim2.fromOffset(0, 29), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2, Shadow = 2, ShadowColor = Ui.BLACK, ShadowTransparency = 0.55, Parent = carsRow })
	Ui.onTap(carsRow, function()
		openPanel("garage")
	end)
	-- 14 + car 18 + 5 + words + 14.
	fitPill(carsShadow, carsRow, carsText, 51)
	Ui.new("Frame", { Name = "CarsGap", Size = UDim2.fromOffset(1, 12), BackgroundTransparency = 1, LayoutOrder = 4, Parent = center })
	local goalShadow, goalFace = Ui.shadowed({ Name = "GoalTracker", Size = UDim2.fromOffset(0, 25), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 5, Parent = center }, { radius = 14, stroke = 2.5, drop = 3, colors = "navy" })
	local goalRow = Ui.new("TextButton", { Name = "Row", Text = "", AutoButtonColor = false, ZIndex = 2, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, -3), Size = UDim2.fromOffset(0, 25), AutomaticSize = Enum.AutomaticSize.X, Parent = goalShadow }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 8) }),
	})
	local gtIcon = Ui.new("Frame", { Size = UDim2.fromOffset(22, 22), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.85, LayoutOrder = 1, Parent = goalRow }, { Ui.round() })
	local gtEmoji = Ui.text({ Text = "", TextSize = 13, Size = UDim2.fromScale(1, 1), Parent = gtIcon })
	local gtText = Ui.text({ Text = "", TextSize = 13, Size = UDim2.fromOffset(0, 25), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2, Shadow = 1.5, ShadowColor = Ui.BLACK, ShadowTransparency = 0.55, Parent = goalRow })
	local gtBar = Ui.new("Frame", { Size = UDim2.fromOffset(44, 6), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.75, LayoutOrder = 3, Parent = goalRow }, { Ui.corner(3) })
	local gtFill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromHex("#76ff03"), BorderSizePixel = 0, Parent = gtBar }, { Ui.corner(3) })
	-- Pulses amber while there's something to collect (the web's chest-glow).
	-- 2 + icon 22 + 6 + words + 6 + bar 44 + 8.
	fitPill(goalShadow, goalRow, gtText, 88)
	local gtGlow = Fly.glow(goalFace, 14)
	-- New towns: a red dot on its corner while there's a next goal they haven't looked at (client/Guide).
	goalDot = Guide.goalDot(goalShadow)
	-- The column's spacing by what you see (Ui.edges): its first block's top on the HUD's top
	-- line (10 from the top, level with the corner pieces) and 10 between blocks, whichever of
	-- them show (Kegan, 2026-12-21: "top and bottom padding consistent with spacing in between").
	-- The spacers only stand between two blocks that show.
	local COLUMN_EDGE = 10
	local placing = false
	local function placeCentre()
		if placing then
			return
		end
		placing = true
		local kids: { GuiObject } = {}
		for _, k in center:GetChildren() do
			if k:IsA("GuiObject") then
				table.insert(kids, k)
			end
		end
		table.sort(kids, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		local first: GuiObject? = nil
		for i, k in kids do
			local gap = string.sub(k.Name, -3) == "Gap"
			if not gap and k.Visible and not first then
				first = k
			elseif gap then
				local before, after = nil, nil
				for j = i - 1, 1, -1 do
					if kids[j].Visible and string.sub(kids[j].Name, -3) ~= "Gap" then
						before = kids[j]
						break
					end
				end
				for j = i + 1, #kids do
					if kids[j].Visible and string.sub(kids[j].Name, -3) ~= "Gap" then
						after = kids[j]
						break
					end
				end
				local want = before ~= nil and after ~= nil
				if want then
					local _, below = Ui.edges(before :: GuiObject)
					local above = Ui.edges(after :: GuiObject)
					local h = math.max(0, COLUMN_EDGE + below + above)
					if k.Size.Y.Offset ~= h then
						k.Size = UDim2.fromOffset(1, h)
					end
				end
				if k.Visible ~= want then
					k.Visible = want
				end
			end
		end
		local lift = if first then (Ui.edges(first)) else 0
		local y = COLUMN_EDGE + lift
		if center.Position.Y.Offset ~= y then
			center.Position = UDim2.new(0.5, 0, 0, y)
		end
		placing = false
	end
	local function watchCentre(k: Instance)
		if k:IsA("GuiObject") then
			k:GetPropertyChangedSignal("Visible"):Connect(function()
				task.defer(placeCentre)
			end)
		end
	end
	for _, k in center:GetChildren() do
		watchCentre(k)
	end
	center.ChildAdded:Connect(function(k)
		watchCentre(k)
		task.defer(placeCentre)
	end)
	placeCentre()
	ctx.placeCentre = placeCentre
	gtGlow.Visible = false
	-- Tapping it opens the Goals menu (Kegan, 2026-12-09: the tracker goes there).
	local tracked: any = nil
	Ui.onTap(goalRow, function()
		openPanel("goals")
	end)

	-- ── Top right: fuel, trophies, sound ──────────────────────────────────────────────────────
	local right = Ui.new("Frame", { Name = "Right", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(260, 110), BackgroundTransparency = 1, Parent = root })
	local fuelButton = Ui.new("TextButton", { Name = "Fuel", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(200, 24), Parent = right })
	local fuelShadow, fuelBar = Ui.shadowed({ Position = UDim2.fromOffset(2.5, 2.5), Size = UDim2.fromOffset(165, 19), Parent = fuelButton }, { radius = 12, stroke = 2.5, drop = 0, color = Color3.fromHex("#1f3358") })
	fuelShadow.Position = UDim2.fromOffset(2.5, 5.5)
	fuelBar.Position = UDim2.fromOffset(0, -3)
	fuelBar.ClipsDescendants = true
	local fuelFill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = fuelBar }, {
		-- (Deep enough for the white number: on pale yellow "46/46" couldn't be read.)
		Ui.gradient("#ffa726", "#e67700", 0.5),
		Ui.corner(10),
	})
	local fuelText = Ui.text({ Text = "0/0", TextSize = 15, Size = UDim2.fromScale(1, 1), ZIndex = 2, Shadow = 2, Parent = fuelBar })
	Icons.draw("fuel", fuelButton, 24, nil, nil, UDim2.new(1, 0, 0, 0), Vector2.new(1, 0))
	Ui.onTap(fuelButton, function()
		openPanel("need", { res = "fuel", missing = 0 })
	end)
	fuelButton:SetAttribute("Tut", "fuel")
	-- (An outline as well as the shadow: the plain bold line was hard to read over snow on a
	-- phone, Studio check 2026-12-25.)
	local fuelSub = Ui.text({ Name = "FuelSub", Text = "", TextSize = 13, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 28), Size = UDim2.fromOffset(260, 16), TextXAlignment = Enum.TextXAlignment.Right, Stroke = 1.5, Shadow = 2, Parent = right })
	TapTip.mark(fuelSub, "Fuel refill rate: faster at levels 15, 30, 50 and 75")
	local rightRow = Ui.new("Frame", { Name = "Keys", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 48), Size = UDim2.fromOffset(360, Ui.HUD_TILE + 8), BackgroundTransparency = 1, Parent = right }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	-- Trophies first (far left), as tall as the keys beside it and on their centre line (Ui.hudTile).
	local tile = Ui.HUD_TILE
	local trophySlot = Ui.new("Frame", { Name = "TrophySlot", Size = UDim2.fromOffset(60, tile + 8), BackgroundTransparency = 1, LayoutOrder = -10, Parent = rightRow })
	local trophyShadow = Ui.pill({ Name = "Trophies", Position = UDim2.fromOffset(0, 5.5), Size = UDim2.fromOffset(0, tile), AutomaticSize = Enum.AutomaticSize.X, Parent = trophySlot }, 12)
	local trophyRow = Ui.new("TextButton", { Name = "Row", Text = "", AutoButtonColor = false, ZIndex = 2, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, -3), Size = UDim2.fromOffset(0, tile), AutomaticSize = Enum.AutomaticSize.X, Parent = trophyShadow }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 12) }),
	})
	Icons.draw("trophy", trophyRow, 22, Ui.WHITE).LayoutOrder = 1
	local trophyText = Ui.text({ Text = "0", TextSize = 22, Size = UDim2.fromOffset(0, tile), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2, Shadow = 2, ShadowColor = Ui.BLACK, ShadowTransparency = 0.55, Parent = trophyRow })
	Ui.onTap(trophyRow, function()
		openPanel("friends", "leaders")
	end)
	TapTip.hold(trophyRow, "Leaderboards")
	-- 10 + trophy 22 + 6 + words + 12.
	fitPill(trophyShadow, trophyRow, trophyText, 50)
	local function fitSlot()
		trophySlot.Size = UDim2.fromOffset(trophyShadow.Size.X.Offset, tile + 8)
	end
	trophyShadow:GetPropertyChangedSignal("Size"):Connect(fitSlot)
	fitSlot()
	-- (The sound key that sat here is gone: the Menu's Sound settings do the same, and the row
	-- needed fewer keys, Kegan 2026-12-26.)

	-- Menus with a button of their own in this row (client/Panels with `hudButton`, by `hudOrder`:
	-- the Star Pass and Daily Deals). Each returns the refresh to run with the town's state.
	local panelButtons: { (any) -> () } = {}
	for _, mod in PANELS do
		if mod.hudButton then
			table.insert(panelButtons, mod.hudButton(rightRow, ctx))
		end
	end
	-- Alike menus' keys fold into one key each, with a drop-down card (client/KeyGroups).
	KeyGroups.build(rightRow, ctx)

	-- The keys row keeps clear of the goal tracker: on a narrower screen (a 1280-wide laptop) the
	-- trophy pill at its left end reached over the tracker's end (Kegan, 2026-12-15). The row stays
	-- up in its place by the fuel bar and shrinks just enough to fit (Kegan: "I want them to fit
	-- up here"); only on a screen too narrow for even KEYS_MIN does it drop under the tracker.
	local KEYS_Y, KEYS_GAP, KEYS_MIN = 48, 12, 0.7
	-- On a phone the keys draw bigger (about as big as the right column's buttons): at the HUD's
	-- size they were 25 points, small to tap (Studio phone check 2026-12-25). The row's box keeps
	-- its 360-wide footprint, so the top-centre stack keeps its room.
	-- (No new locals here: Hud's start function is at Luau's 200-local limit.)
	local keysFit = Ui.new("UIScale", { Name = "KeysFit", Scale = 1, Parent = rightRow })
	local function keysClear()
		local list = rightRow:FindFirstChildOfClass("UIListLayout")
		local s = scale.Scale
		if not list or s <= 0 or keysFit.Scale <= 0 then
			return
		end
		local rowRight = (rightRow.AbsolutePosition.X + rightRow.AbsoluteSize.X) / s
		-- (pcall: the preview harness has no laid-out content size until it gives one.)
		local okSize, content = pcall(function()
			return list.AbsoluteContentSize
		end)
		if not okSize then
			return
		end
		-- The row's full width in Root units (AbsoluteContentSize includes KeysFit).
		local natural = content.X / s / keysFit.Scale
		local trackerRight = (goalShadow.AbsolutePosition.X + goalShadow.AbsoluteSize.X) / s
		local trackerBottom = (goalShadow.AbsolutePosition.Y - right.AbsolutePosition.Y + goalShadow.AbsoluteSize.Y) / s
		local big = if root.Size.Y.Offset > 0 and root.Size.Y.Offset < 700 then 1.45 else 1
		local wide = math.floor(360 / big)
		if rightRow.Size.X.Offset ~= wide then
			rightRow.Size = UDim2.fromOffset(wide, tile + 8)
		end
		-- (6 lower on a phone: the bigger keys' badges touched the fuel line, Studio check.)
		local fit, y = big, KEYS_Y + (if big > 1 then 6 else 0)
		if goalShadow.Visible and center.Visible and natural > 0 then
			local room = rowRight - (trackerRight + KEYS_GAP)
			if room < natural * big then
				fit = room / natural
				if fit < KEYS_MIN then
					fit, y = big, math.max(y, math.ceil(trackerBottom + KEYS_GAP - 4))
				end
			end
		end
		fit = math.floor(fit * 100) / 100
		if math.abs(keysFit.Scale - fit) > 0.005 then
			keysFit.Scale = fit
		end
		if rightRow.Position.Y.Offset ~= y then
			rightRow.Position = UDim2.new(1, 0, 0, y)
			-- (The top-centre stack and toasts start under it now: client/RacewayHud.layout.)
			root:SetAttribute("KeysY", y)
		end
	end
	for _, g in { goalShadow :: Instance, rightRow, center } do
		(g :: GuiObject):GetPropertyChangedSignal("AbsoluteSize"):Connect(keysClear)
		;(g :: GuiObject):GetPropertyChangedSignal("Visible"):Connect(keysClear)
	end
	goalShadow:GetPropertyChangedSignal("AbsolutePosition"):Connect(keysClear)
	local keysList = rightRow:FindFirstChildOfClass("UIListLayout")
	if keysList then
		keysList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(keysClear)
	end
	task.defer(keysClear)
	ctx.keysClear = keysClear -- (for previews: tools/emulate/clicks.luau)

	-- On a phone the row keeps three keys up and folds the rest behind a + key (Kegan picked it
	-- 2026-12-20): the whole row ran across most of the screen's top. Tapping + shows the others
	-- (see foldKeys). A red dot on + says one of the folded keys has news. Laptops keep the whole
	-- row.
	local KEEP_UP = 3
	local moreSlot, moreFace = Ui.hudTile(rightRow, "MoreSlot", 100)
	Ui.text({ Name = "Plus", Text = "+", TextSize = 30, TextColor3 = Ui.INK, Position = UDim2.fromOffset(0, 2), Size = UDim2.fromScale(1, 1), Parent = moreFace })
	moreSlot.Visible = false
	local moreDot, moreDotText = Ui.badge(moreFace, Color3.fromHex("#ff5252"))
	Ui.setText(moreDotText, "!")
	local keysMore = Ui.new("Frame", { Name = "KeysMore", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, KEYS_Y + tile + 14), Size = UDim2.fromOffset(360, tile + 8), BackgroundTransparency = 1, Visible = false, Parent = right }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local moreOpenedAt = 0
	local function compactKeys(): boolean
		return root.Size.Y.Offset > 0 and root.Size.Y.Offset < 700
	end
	local function hasNews(slot: Instance): boolean
		for _, d in slot:GetDescendants() do
			if d.Name == "Badge" and d:IsA("GuiObject") and d.Visible then
				return true
			end
		end
		return false
	end
	-- At the phone's bigger key size a second row of six keys ran off the screen's right edge and
	-- over the right column (Studio phone check 2026-12-25), so + now turns the row's page in
	-- place: the next three keys take the same spot, and on the last page + reads X and turns back
	-- to the first. It turns back by itself after a while too. (KeysMore holds the keys of the
	-- other pages, out of sight; the page is moreSlot's "Page" attribute.)
	local function foldKeys()
		local keys: { GuiObject } = {}
		for _, holder in { rightRow, keysMore } do
			for _, c in holder:GetChildren() do
				if c:IsA("GuiObject") and c ~= moreSlot then
					table.insert(keys, c)
				end
			end
		end
		-- (The trophy pill goes last: it's the least used.)
		table.sort(keys, function(a, b)
			local la = if a.Name == "TrophySlot" then 1 else 0
			local lb = if b.Name == "TrophySlot" then 1 else 0
			if la ~= lb then
				return la < lb
			end
			return a.LayoutOrder < b.LayoutOrder
		end)
		local compact = compactKeys()
		local shownKeys = 0
		for _, k in keys do
			if k.Visible then
				shownKeys += 1
			end
		end
		local pages = if compact then math.max(1, math.ceil(shownKeys / KEEP_UP)) else 1
		local page = (moreSlot:GetAttribute("Page") or 0) :: number
		if page >= pages or (page > 0 and os.clock() - moreOpenedAt > 6 and not KeyGroups.isOpen()) then
			page = 0
		end
		moreSlot:SetAttribute("Page", page)
		local i, news = 0, false
		for _, k in keys do
			local onPage = not compact
			if compact and k.Visible then
				onPage = i // KEEP_UP == page
				i += 1
				if not onPage then
					news = news or hasNews(k)
				end
			end
			local holder = if onPage then rightRow else keysMore
			if k.Parent ~= holder then
				k.Parent = holder
			end
		end
		moreSlot.Visible = pages > 1
		local plus = moreFace:FindFirstChild("Plus") :: TextLabel?
		if plus then
			local want = if page == pages - 1 and pages > 1 then "X" else "+"
			if plus.Text ~= want then
				Ui.setText(plus, want)
			end
		end
		moreDot.Visible = news
		if keysMore.Visible then
			keysMore.Visible = false
		end
	end
	ctx.turnKeys = function() -- (previews press it too: tools/emulate/clicks.luau)
		moreSlot:SetAttribute("Page", ((moreSlot:GetAttribute("Page") or 0) :: number) + 1)
		moreOpenedAt = os.clock()
		foldKeys()
	end
	Ui.onTap(moreFace, ctx.turnKeys)
	ctx.foldKeys = foldKeys -- (for previews: tools/emulate/clicks.luau)

	-- ── Bottom: SHOP, CARS, SOCIAL, CHAT, EDIT and RACE; Goals and Collect All on the right ───
	-- One dock along the bottom, in the middle (Kegan picked it 2026-12-20, "Perfect the mobile UI
	-- and HUD"): its width follows the buttons shown (fitBar), so it stays centred.
	local bar = Ui.new("Frame", { Name = "BottomBar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.fromOffset(6 * 66 + 5 * 8, 80), BackgroundTransparency = 1, Parent = root }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local function fitBar()
		local n = 0
		for _, c in bar:GetChildren() do
			if c:IsA("GuiObject") and c.Visible then
				n += 1
			end
		end
		local want = UDim2.fromOffset(math.max(1, n * 66 + math.max(0, n - 1) * 8), 80)
		if bar.Size ~= want then
			bar.Size = want
		end
	end
	local function iconButton(order: number, colors: string, icon: string, label: string, onClick: () -> ()): (Frame, GuiObject)
		local holder = Ui.new("Frame", { Name = label, Size = UDim2.fromOffset(66, 80), BackgroundTransparency = 1, LayoutOrder = order, Parent = bar })
		local c = Ui.colors(colors)
		local _, face = Ui.button({ Position = UDim2.fromOffset(9, 15), Size = UDim2.fromOffset(48, 48), Parent = holder }, colors, onClick, { radius = 16, stroke = 3, drop = 5, soft = 4, dark = 0.3, gloss = 0.6, shade = 0.82 })
		local mid = Color3.fromHex(c[1]):Lerp(Color3.fromHex(c[2]), 0.5)
		if icon == "robux" then
			Ui.textStroke(2, LINE).Parent = Icons.robux(face, 32, Ui.WHITE, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
			Ui.shine(face, 3.2)
		else
			Icons.draw(icon, face, 31, Ui.WHITE, mid, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		end
		holder:GetPropertyChangedSignal("Visible"):Connect(fitBar)
		Ui.text({ Text = label, TextSize = 15, Position = UDim2.fromOffset(-10, 64), Size = UDim2.new(1, 20, 0, 16), Shadow = 2, Stroke = 1.5, StrokeColor = LINE, Parent = holder })
		-- Where the tutorial's pulse goes (client/Popups/Tutorial): "shop", "cars", "edit".
		face:SetAttribute("Tut", string.lower(label))
		return holder, face
	end
	local shopButton = iconButton(1, "shop", "shop", "SHOP", function()
		openPanel("shop")
	end)
	local carsButton = iconButton(2, "showroom", "car", "CARS", function()
		openPanel("cars")
	end)
	-- Friends, visiting towns and joining friends (Panels/Friends).
	-- (With crew invites waiting, counted on its badge, it opens on the Crew tab they're on.)
	local socialButton, socialFace = iconButton(3, "friends", "friends", "SOCIAL", function()
		openPanel("friends", if #CrewInvites.waiting() > 0 then "clan" else nil)
	end)
	local inviteBadge, inviteText = Ui.badge(socialFace)
	-- Roblox's own chat (TextChatService), only for players Roblox lets chat.
	local chatButton = iconButton(4, "chat", "chat", "CHAT", function()
		close()
		pcall(function()
			StarterGui:SetCore("ChatActive", not StarterGui:GetCore("ChatActive"))
		end)
	end)
	local editButton = iconButton(5, "edit", "cone", "EDIT", function()
		close()
		-- In your own home, EDIT furnishes it (Kegan, 2026-12-21: same button, its use goes by where
		-- you are); everywhere else it edits your town.
		local okFurnish, HomeFurnish = pcall(function()
			return require(script.Parent:WaitForChild("HomeFurnish", 1)) :: any
		end)
		if okFurnish and HomeFurnish and HomeFurnish.inside() then
			if not HomeFurnish.active() then
				task.spawn(HomeFurnish.go)
			end
			return
		end
		-- Over someone else's town (a visit from above): home first, EDIT is for your own.
		if ctx.leaveVisit then
			ctx.leaveVisit()
		end
		TownCamera.setWalking(false)
		TownCamera.setFree(false)
		-- During the tutorial edit mode opens on Move (roads and the rest come after), as the web.
		local s = store.useGame.getState()
		Placement.edit(root, ctx, if (s.tutorial or 99) >= 99 then nil else "move")
	end)
	-- The Robux Store, last in the dock and shining now and then like a Roblox hit's store button
	-- (it was a big tile under the counters). Opens the Store on its passes (the gems pill opens
	-- it on gems). Shown once the tutorial is done (players couldn't find it at all; Kegan,
	-- 2026-12-11).
	local robuxStore, robuxFace = iconButton(6, "robux", "robux", "STORE", function()
		openPanel("store")
	end)
	robuxStore.Name = "Store"
	robuxStore.Visible = false
	robuxFace:SetAttribute("Tip", "Store")
	fitBar()
	-- ── The right-hand column: Race at the foot, then Goals, Collect All, Drive, the free camera
	-- and Warp, every tile the same size on one centre line, evenly spaced, no words under them.
	-- Hidden tiles close the gap (restack).
	local COL_RIGHT = 10 + 42 -- the column's centre line, from the right edge (Race is 84 wide)
	local TILE = 56
	local TILE_H = TILE + 5 -- with its drop
	local COL_GAP = 12
	local column: { { frame: GuiObject, order: number, height: number } } = {}
	-- How far up from the screen's foot the column reaches (the city minimap keeps clear of it).
	local columnTop = 10 + 61
	-- On a short screen (a small Android on its side) a full column reached up over the top-right
	-- keys: the tiles that don't fit under them go in a second column just left of the first, top
	-- edges level with its top tile, going down (Studio check, 2026-12-21).
	local KEYS_BOTTOM = 10 + 48 + Ui.HUD_TILE + 8 -- the top-right keys row's foot (Right, Keys)
	local function restack()
		table.sort(column, function(a, b)
			return a.order < b.order
		end)
		local shown = {}
		for _, it in column do
			if it.frame.Visible then
				table.insert(shown, it)
			end
		end
		local base = 10 + 61 + 5 + COL_GAP -- above Race
		local rh = root.Size.Y.Offset
		-- (A phone's keys draw 1.45x, Hud keysClear: their foot is that much lower.)
		local room = if rh > 0 then rh - KEYS_BOTTOM - (if rh < 700 then math.ceil((Ui.HUD_TILE + 8) * 0.45) + 6 else 0) - COL_GAP else math.huge
		local y = base
		local fits = #shown
		for i, it in shown do
			if y + it.height > room then
				fits = i - 1
				break
			end
			y += it.height + COL_GAP
		end
		y = base
		for i = 1, fits do
			local it = shown[i]
			it.frame.Position = UDim2.new(1, -(COL_RIGHT - 30), 1, -y)
			y += it.height + COL_GAP
		end
		columnTop = y - COL_GAP
		-- The rest, from the column's top down.
		local top = columnTop
		for i = fits + 1, #shown do
			local it = shown[i]
			it.frame.Position = UDim2.new(1, -(COL_RIGHT - 30) - 60 - COL_GAP, 1, -(top - it.height))
			top -= it.height + COL_GAP
		end
		ctx.columnLeft = COL_RIGHT + 30 + (if fits < #shown then 60 + COL_GAP else 0)
	end
	ctx.restack = restack
	root:GetPropertyChangedSignal("Size"):Connect(restack)
	-- A tile holder (60 wide, the tile at x 2) joins the column at `order` (1 = lowest).
	local function joinColumn(frame: GuiObject, order: number, height: number?)
		frame.AnchorPoint = Vector2.new(1, 1)
		table.insert(column, { frame = frame, order = order, height = height or TILE_H })
		frame:GetPropertyChangedSignal("Visible"):Connect(restack)
		restack()
	end
	ctx.column = joinColumn
	ctx.columnTop = function(): number
		return columnTop
	end
	-- How far left of the screen's right edge the column's tiles reach.
	ctx.columnLeft = COL_RIGHT + 30
	local race = Ui.new("Frame", { Name = "Race", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -10), Size = UDim2.fromOffset(84, 66), BackgroundTransparency = 1, Parent = root })
	local _, raceFace = Ui.button({ Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(84, 61), Parent = race }, "green", function()
		openPanel("race")
	end, { radius = 18, stroke = 3, drop = 5, soft = 4, dark = 0.3, gloss = 0.55, shade = 0.82 })
	raceFace:SetAttribute("Tut", "race")
	Icons.draw("flag", raceFace, 30, Ui.WHITE, Color3.fromHex("#5cce47"), UDim2.new(0.5, 0, 0, 6), Vector2.new(0.5, 0))
	Ui.text({ Text = "RACE", TextSize = 22, Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 22), Shadow = 2.5, Stroke = 2, StrokeColor = Color3.fromHex("#14501a"), Parent = raceFace })
	-- A pill in RACE's flag's place (Kegan's Race rebuild, 2026-12-21) says when racing has news: the
	-- Grand Prix's countdown in its last 10 minutes and LIVE while it runs (red), NEW when today's
	-- Daily Run is waiting (gold), and the wait for enough fuel when there isn't (navy). Hidden
	-- otherwise, so the button stays quiet most of the time. (It stays inside the button: on its
	-- top edge it covered the flag and touched the tile above. Kegan, 2026-12-28.)
	do
		local HubEvents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HubEvents")) :: any
		local Daily = require(script.Parent.RacePages.Daily) :: any
		local flag = raceFace:FindFirstChild("Icon") :: Frame
		local pill = Ui.new("Frame", { Name = "RacePill", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 15), Size = UDim2.fromOffset(64, 20), BackgroundColor3 = Ui.WHITE, Visible = false, ZIndex = 8, Parent = raceFace }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
		local grad = Ui.gradient("#ff6b6b", "#e0262b")
		grad.Parent = pill
		local label = Ui.text({ Name = "Label", Text = "", TextSize = 14, Size = UDim2.fromScale(1, 1), Stroke = 1.5, ZIndex = 8, Parent = pill })
		local COLORS = { red = { "#ff6b6b", "#e0262b" }, gold = { "#ffe27a", "#ffb300" }, navy = { "#4a6fb5", "#1f3358" } }
		local shown = ""
		local function update()
			local s = store.useGame.getState()
			local t = workspace:GetServerTimeNow()
			local text, look = "", "red"
			local st = HubEvents.state(t)
			local gpIn = HubEvents.nextStart("race", t) - t
			if st.id == "race" and st.phase == "live" then
				text = "GP LIVE"
			elseif gpIn <= 600 then
				text = `GP {HubEvents.clock(gpIn)}`
			elseif s.cars and #s.cars > 0 and (s.fuel or 0) < data.RACE_FUEL then
				local every = TownFuel.regenSeconds(s)
				local wait = math.max(0, every - math.floor((now() - (s.fuelUpdatedAt or now())) / 1000))
				text, look = `⛽ {HubEvents.clock(wait + every * math.max(0, data.RACE_FUEL - (s.fuel or 0) - 1))}`, "navy"
			elseif s.cars and #s.cars > 0 and (s.tutorial or 99) >= 99 and Daily.due(s) then
				text, look = "NEW", "gold"
			end
			local key = `{text}|{look}`
			if key == shown then
				return
			end
			shown = key
			pill.Visible = text ~= ""
			flag.Visible = text == ""
			if text ~= "" then
				Ui.setText(label, text)
				pill.Size = UDim2.fromOffset(math.clamp(math.ceil(Ui.textWidth(text, 14)) + 16, 46, 72), 20)
				grad.Color = Ui.seq(COLORS[look][1], COLORS[look][2])
				label.TextColor3 = if look == "gold" then Ui.INK else Ui.WHITE
				local stroke = label:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Enabled = look ~= "gold"
				end
			end
		end
		update()
		task.spawn(function()
			while race.Parent do
				task.wait(1)
				pcall(update)
			end
		end)
	end

	-- Drive: hops in your race car to drive round the shared world (server/Drive), with the camera
	-- behind it; My Town always brings you back to the view over your own town, wherever you were.
	local walk = Ui.new("Frame", { Name = "Walk", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(60, TILE_H), BackgroundTransparency = 1, Parent = root })
	joinColumn(walk, 2)
	local walkIcon: GuiObject? = nil
	local _, walkFace = Ui.button({ Name = "WalkButton", Position = UDim2.fromOffset(2, 0), Size = UDim2.fromOffset(TILE, TILE), Parent = walk }, "gem", function()
		TownCamera.setWalking(not TownCamera.isWalking())
	end, { radius = 16, stroke = 3, drop = 5, soft = 4, dark = 0.3, gloss = 0.6 })
	-- The car (or the town), centred in the tile: a baked picture, as emoji sit high and to one side.
	local function setWalkIcon(kind: string)
		if walkIcon then
			walkIcon:Destroy()
		end
		walkIcon = Icons.picture(kind, walkFace, 38)
		walkIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		walkIcon.Position = UDim2.fromScale(0.5, 0.5)
	end
	setWalkIcon("car")
	-- (No words under the tile: the icon says it, and a held tap or hover names it.)
	walkFace:SetAttribute("Tip", "Drive")
	-- (What the "drive" tip pulses, client/Popups/Tips.)
	walkFace:SetAttribute("Tut", "drive")
	TownCamera.onWalking(function(on: boolean)
		setWalkIcon(if on then "town" else "car")
		walkFace:SetAttribute("Tip", if on then "My Town" else "Drive")
		-- The server puts them in their car, or takes them out and back home.
		-- (A walk on foot from the Warp menu stays on foot.)
		-- (Back to the view over a town visited from above, Popups/Visit, stays there.)
		if not on and TownCamera.focus() then
			return
		end
		if not on or (Players.LocalPlayer:GetAttribute("Driving") ~= true and not TownCamera.isFootWalk()) then
			-- Driving: the car the garage shows (the one you picked or last drove, else your race car).
			task.spawn(Remote.social, if on then "drive" else "home", if on then GetIn.driveUid() else nil, true)
		end
	end)
	-- The free camera (the web's FreeCamButton): swaps the bird's-eye view for one you can zoom,
	-- pan, turn and tilt down to street level; tapped again, back to the bird's-eye view. It sits
	-- over Drive, which it leaves as it is. The first couple of times a toast says how to steer.
	local cam = Ui.new("Frame", { Name = "FreeCam", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(60, TILE_H), BackgroundTransparency = 1, Parent = root })
	joinColumn(cam, 3)
	local camTips = 0
	local _, camFace = Ui.button({ Name = "FreeCamButton", Position = UDim2.fromOffset(2, 0), Size = UDim2.fromOffset(TILE, TILE), Parent = cam }, "navy", function()
		local on = not TownCamera.isFree()
		TownCamera.setFree(on)
		if on and TownCamera.isFree() and camTips < 2 then
			camTips += 1
			toast(if UserInputService.TouchEnabled then "Pinch to zoom, two fingers to turn and tilt" else "WASD to fly, Space up, Shift down, Ctrl for speed")
		end
	end, { radius = 16, stroke = 3, drop = 5, soft = 4, dark = 0.3, gloss = 0.6 })
	local NAVY_MID = Color3.fromHex("#2a426c")
	local camIcon = Icons.draw("orbit", camFace, 32, Ui.WHITE, NAVY_MID, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	TownCamera.onFree(function(on: boolean)
		camIcon:Destroy()
		camIcon = Icons.draw(if on then "birdseye" else "orbit", camFace, 32, Ui.WHITE, if on then Color3.fromHex("#4a97f0") else NAVY_MID, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		local g = camFace:FindFirstChildOfClass("UIGradient")
		if g then
			g:Destroy()
		end
		local c = if on then { "#6ab4ff", "#3a86ea" } else Ui.colors("navy")
		Ui.gradient(c[1], c[2]).Parent = camFace
	end)
	TownCamera.onWalking(function(on: boolean)
		if on then
			setShown(cam, false)
		end
	end)
	-- The keys fly the free camera only over the plain town, not while a menu is open.
	TownCamera.setFreeKeys(function()
		return current == nil
	end)
	-- The server can start a drive too (Visit in the Social menu drives you over). Getting out of
	-- the car (client/GetIn) leaves them on foot, still out in the world; Town goes back.
	Players.LocalPlayer:GetAttributeChangedSignal("Driving"):Connect(function()
		local driving = Players.LocalPlayer:GetAttribute("Driving") == true
		if driving and not TownCamera.isWalking() then
			TownCamera.setWalking(true)
		end
	end)
	-- Screenshot mode and Save picture, above the free camera button (client/ShotMode); shown
	-- only while the free camera is on.
	local shotDock = ShotMode.dock(root, ctx)
	shotDock.Visible = false
	joinColumn(shotDock, 9, TILE_H * 2 + COL_GAP)
	TownCamera.onFree(function(on: boolean)
		setShown(shotDock, on and wants(cam))
	end)
	-- Your cars (client/Panels/MyCars): out in the world, on foot or driving, a car tile just over
	-- Race opens the car picker; the car tapped there comes to the road beside you (GetIn.spawn).
	-- V does the same on a keyboard.
	local callTile = Ui.new("Frame", { Name = "CallCar", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(60, TILE_H), BackgroundTransparency = 1, Visible = false, Parent = root })
	local _, callFace = Ui.button({ Name = "CallCarButton", Position = UDim2.fromOffset(2, 0), Size = UDim2.fromOffset(TILE, TILE), Parent = callTile }, "showroom", function()
		openPanel("mycars")
	end, { radius = 16, stroke = 3, drop = 5, soft = 4, dark = 0.3, gloss = 0.6 })
	local callIcon = Icons.picture("car", callFace, 38)
	callIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	callIcon.Position = UDim2.fromScale(0.5, 0.5)
	callFace:SetAttribute("Tip", if UserInputService.KeyboardEnabled then "Your cars (V)" else "Your cars")
	joinColumn(callTile, 0.5)
	local callAllowed = false
	local function paintCall()
		setShown(callTile, callAllowed and GetIn.canPick())
		-- (Into a race, or another screen took the camera: the picker closes.)
		if current == "mycars" and not wants(callTile) then
			close()
		end
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.KeyCode == Enum.KeyCode.V and not processed and wants(callTile) then
			if current == "mycars" then
				close()
			elseif current == nil then
				openPanel("mycars")
			end
		end
	end)
	TownCamera.onWalking(function()
		task.defer(paintCall)
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("Driving"):Connect(paintCall)
	GetIn.onChange(paintCall)
	-- (Roblox's jump button is placed left of RACE by client/GetIn placeFoot.)

	-- Goals over Collect All, one block of the column.
	local dock = Ui.new("Frame", { Name = "Dock", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(60, TILE_H * 2 + COL_GAP), BackgroundTransparency = 1, Parent = root })
	joinColumn(dock, 1, TILE_H * 2 + COL_GAP)
	local _, goalsFace = Ui.button({ Name = "Goals", Position = UDim2.fromOffset(2, 0), Size = UDim2.fromOffset(TILE, TILE), Parent = dock }, "garage", function()
		openPanel("goals")
	end, { radius = 16, stroke = 3, drop = 5, soft = 4, dark = 0.3, gloss = 0.6 })
	Icons.draw("goals", goalsFace, 34, Ui.WHITE, Color3.fromHex("#3e86ea"), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	goalsFace:SetAttribute("Tut", "goals")
	TapTip.hold(goalsFace, "Goals")
	local goalBadge, goalBadgeText = Ui.badge(goalsFace, Color3.fromHex("#ff5252"))
	-- (3 lower than other tiles' badges: at the usual spot its ring touched the tile above.)
	goalBadge.Position = UDim2.new(1, 7, 0, -4)
	-- The gift bell (web GiftBell): friends' helps, gifts and new postcards waiting (server/Mail
	-- keeps the count in the player's "Mail" attribute). Opens the mail once a session by itself.
	local bell = Ui.new("Frame", { Name = "GiftBell", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -94, 1, -194), Size = UDim2.fromOffset(50, 50), BackgroundTransparency = 1, Visible = false, Parent = root })
	local _, bellFace = Ui.button({ Name = "Bell", Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(48, 48), Parent = bell }, "chat", function()
		openPanel("gifts")
	end, { radius = 14, stroke = 3, drop = 4, dark = 0.3 })
	Ui.emojiIcon({ Text = "🎁", TextSize = 26, Size = UDim2.fromScale(1, 1), Parent = bellFace })
	local bellBadge, bellText = Ui.badge(bellFace)
	bellBadge.Visible = true
	local mailShown = false
	-- The challenge bell (web ChallengeBell): live drag races other players here have asked for
	-- (client/LiveDuels). It sits beside the gift bell, or in its place when there's no mail.
	local duelBell = Ui.new("Frame", { Name = "RaceBell", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -94, 1, -194), Size = UDim2.fromOffset(50, 50), BackgroundTransparency = 1, Visible = false, Parent = root })
	local _, duelFace = Ui.button({ Name = "Bell", Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(48, 48), Parent = duelBell }, "garage", function()
		openPanel("invites")
	end, { radius = 14, stroke = 3, drop = 4, dark = 0.3 })
	Ui.emojiIcon({ Text = "🏁", TextSize = 26, Size = UDim2.fromScale(1, 1), Parent = duelFace })
	local duelBadge, duelText = Ui.badge(duelFace)
	duelBadge.Visible = true
	-- After the welcome-back and daily screens have had their turn.
	local startedAt = os.clock()
	local collectShadow, collect = Ui.shadowed({ Name = "CollectAll", Position = UDim2.fromOffset(2, TILE_H + COL_GAP), Size = UDim2.fromOffset(TILE, TILE), Parent = dock }, { radius = 16, stroke = 3, drop = 5, dark = 0.3, class = "TextButton", color = Color3.fromHex("#ffca28") })
	local _ = collectShadow
	local inner = Ui.new("Frame", { Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4), BackgroundColor3 = Ui.WHITE, ZIndex = 0, Parent = collect }, {
		Ui.corner(14),
		Ui.new("UIGradient", { Rotation = 70, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex("#ffe97a")), ColorSequenceKeypoint.new(0.6, Color3.fromHex("#ffc21a")), ColorSequenceKeypoint.new(1, Color3.fromHex("#f39b00")) }) }),
	})
	local bolt = Icons.draw("bolt", collect, 30, Color3.fromHex("#7a4a00"), nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	TapTip.hold(collect, "Do it all: fix, fuel, collect, restart")
	local readyBadge, readyText = Ui.badge(collect)
	readyBadge.Position = goalBadge.Position
	-- The recharge countdown: a corner badge on the tile (as Goals' count), not words under it.
	local coolChip = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 8, 1, 6), Size = UDim2.fromOffset(32, 18), BackgroundColor3 = Color3.fromHex("#263238"), Visible = false, ZIndex = 3, Parent = collect }, { Ui.corner(9), Ui.stroke(2, Ui.WHITE) })
	local coolText = Ui.text({ Text = "", TextSize = 12, Size = UDim2.fromScale(1, 1), Parent = coolChip })
	-- The server keeps Collect All to once a minute; the ring greys while it recharges.
	local lastCollect = -math.huge
	Ui.onTap(collect, function()
		if now() - lastCollect < store.COLLECT_ALL_MS then
			toast(`Ready again in {math.ceil((store.COLLECT_ALL_MS - (now() - lastCollect)) / 1000)}s`)
			return
		end
		local ok = Remote.act("collectAll")
		if ok then
			lastCollect = now()
		end
	end)

	-- ── Menus ─────────────────────────────────────────────────────────────────────────────────
	openPanel = function(panel: string, arg: any?)
		-- A HUD key tapped through the open menu's backdrop (Ui.panel): its own menu's key closes it,
		-- any other key swaps straight to its menu (one tap, not one to close and one to open).
		if Ui.tapThrough ~= nil and Ui.tapThrough == open and panel == current then
			close()
			return
		end
		-- Menus opened from the edit bar (Shop, Inventory, a building's Upgrade) keep edit mode
		-- under them, as on the web; the rest go back to the town first.
		if panel ~= "shop" and panel ~= "inventory" and panel ~= "upgrade" and panel ~= "need" then
			Placement.cancel()
		end
		Motion.swapping = open ~= nil
		close(true)
		current = panel
		Hud.opening = panel -- (read as its Panel comes in, above)
		if panel == "edit" then
			Placement.edit(root, ctx, arg)
		elseif panel == "inventory" then
			open = Placement.inventory(ctx)
		elseif panel == "shop" then
			open = Shop.open(ctx, arg)
		elseif panel == "cars" or panel == "garage" or panel == "showroom" or panel == "crates" or (panel == "book" and not PANELS.book) then
			open = Cars.open(ctx, if panel == "cars" then arg elseif panel == "garage" then (arg or "garage") elseif panel == "showroom" then "shop" else panel)
		elseif panel == "upgrade" then
			open = Upgrade.open(ctx, arg)
		elseif panel == "goals" then
			goalDot.seen()
			open = Goals.open(ctx, arg)
		elseif panel == "rescue" then
			open = Rescue.open(ctx)
		elseif panel == "account" or panel == "menu" then
			open = Menu.open(ctx)
		elseif panel == "race" then
			open = RaceMenu.open(ctx, arg)
		elseif panel == "need" then
			open = Menu.need(ctx, arg or store.useGame.getState().need)
		elseif panel == "clan" and PANELS.friends then
			-- The Crew House opens the Social menu's Crew tab.
			current = "friends"
			open = PANELS.friends.open(ctx, "clan")
		elseif PANELS[panel] then
			open = PANELS[panel].open(ctx, arg)
		else
			-- (No placeholder words for players: a menu name nothing draws only goes to the log.)
			warn("[Cartopia] no menu called", panel)
			current = nil
		end
		root:SetAttribute("MenuName", current)
		Motion.swapping = false
		coverHud()
	end

	-- ── Refresh ───────────────────────────────────────────────────────────────────────────────
	local lastXp, lastLevel = -1, -1
	local lastCollectState = ""
	local function refresh()
		local s = store.useGame.getState()
		if s.level == nil then
			return
		end
		if s.xp ~= lastXp or s.level ~= lastLevel then
			lastXp, lastLevel = s.xp, s.level
			local need = data.xpToNext(s.level)
			local pct = math.min(1, s.xp / need)
			if dialFill then
				-- The green ends exactly under the needle: both move in the picture's steps.
				local f = math.round(pct * IconImages.dialFrames)
				if s.xp > 0 then
					f = math.max(f, 1)
				end
				dialFrame(dialFill, f)
				needle.Rotation = -210 + f * IconImages.dialStep
			else
				needle.Rotation = -210 + pct * 240
				arc:paint(function(t)
					return if pct > 0.01 and t <= pct + 0.001 then Color3.fromHex("#76ff03") else Color3.fromHex("#37474f")
				end)
			end
			Ui.setText(levelText, tostring(s.level))
			Ui.setText(xpText, `{if s.xp < 1e6 then Ui.commas(s.xp) else Ui.compact(s.xp)} XP`)
			speedo:SetAttribute("Tip", `Menu: {Ui.commas(s.xp)} / {Ui.commas(need)} XP to level {s.level + 1}`)
		end
		-- (Held still while Lucky Roll's reel spins: Juice.money.)
		local money = Juice.money(s)
		setPill(coins, Ui.compact(money.coins))
		setPill(gems, Ui.compact(money.bucks))
		setPill(parts, Ui.compact(money.parts))
		-- Earning sparkles: a counter that went up bumps, bursts coins and floats its "+120" (client/Juice).
		Juice.watch(money, juicePills, ctx.visiting ~= nil or s.visiting ~= nil)
		local visiting = ctx.visiting
		Ui.setText(townName, if visiting then visiting.townName else s.townName)
		carsShadow.Visible = not visiting
		setPill(carsText, `MY CARS: {#s.cars}`)
		local g = Goals.tracked(s)
		tracked = g
		-- Hidden while visiting, editing, or while the tutorial runs (web Goals.tsx GoalTracker).
		local inTutorial = (s.tutorial or 99) < 99
		goalShadow.Visible = g ~= nil and not Placement.active() and not s.visiting and not inTutorial
		-- New players get the buttons and counters one at a time (shared/Tutorial UNLOCKS, the
		-- web's game/unlocks.ts): coins and the level first, the rest as each is needed.
		local function on(id: string): boolean
			return Tutorial.unlocked(s, id)
		end
		;(gems.Parent :: any).Parent.Visible = on("gems")
		;(parts.Parent :: any).Parent.Visible = on("parts")
		fuelButton.Visible = on("fuel") and not underMenu[fuelButton]
		fuelSub.Visible = on("fuel") and not underMenu[fuelSub]
		carsShadow.Visible = not visiting and on("cars")
		trophySlot.Visible = on("trophies")
		shopButton.Visible = on("shop")
		setShown(robuxStore, (s.tutorial or 0) >= 99)
		fitBar()
		carsButton.Visible = on("cars")
		editButton.Visible = on("edit")
		goalDot.show(s, if g then g.text else nil)
		if g then
			local have = math.min(g.target, g.have)
			local done = have >= g.target
			gtGlow.Visible = done
			Ui.setText(gtEmoji, if done then "✔" else g.icon)
			setPill(gtText, g.text)
			gtFill.Size = UDim2.fromScale(have / math.max(1, g.target), 1)
			local grad = goalFace:FindFirstChildOfClass("UIGradient")
			if grad then
				local c = if done then { "#43a047", "#2e7d32" } else Ui.COLORS.navy
				grad.Color = Ui.seq(c[1], c[2])
			end
		end
		local cap = store.fuelCap(s)
		fuelFill.Size = UDim2.fromScale(math.clamp(s.fuel / math.max(cap, 1), 0, 1), 1)
		fuelFill.Visible = s.fuel > 0
		Ui.setText(fuelText, `{Ui.compact(s.fuel)}/{Ui.compact(cap)}`)
		if s.fuel >= cap then
			Ui.setText(fuelSub, `Fuel full, {TownFuel.rateText(TownFuel.perMin(s))}/min`)
		else
			local wait = math.max(0, TownFuel.regenSeconds(s) - math.floor((now() - s.fuelUpdatedAt) / 1000))
			-- (A clock, not "21s": in the HUD's font the s read as a 5, "in 215", Studio check 2026-12-25.)
			local secs = math.ceil(wait)
			Ui.setText(fuelSub, `+1 fuel in {secs // 60}:{string.format("%02d", secs % 60)}, {TownFuel.rateText(TownFuel.perMin(s))}/min`)
		end
		setPill(trophyText, Ui.compact(s.trophies or 0))
		for _, f in panelButtons do
			f(s)
		end
		KeyGroups.refreshAll()
		local waiting = Players.LocalPlayer:GetAttribute("Mail")
		waiting = if type(waiting) == "number" then waiting else 0
		setShown(bell, waiting > 0 and not visiting and not inTutorial and not Placement.active())
		Ui.setText(bellText, tostring(waiting))
		local challenges = #LiveDuels.waiting()
		local crewAsks = #CrewInvites.waiting()
		inviteBadge.Visible = crewAsks > 0
		Ui.setText(inviteText, tostring(crewAsks))
		setShown(duelBell, challenges > 0 and not visiting and not inTutorial and not Placement.active())
		duelBell.Position = UDim2.new(1, if wants(bell) then -152 else -96, 1, -207)
		Ui.setText(duelText, tostring(challenges))
		-- Pops the mail open once, when nothing else is on screen and the tutorial is done.
		if waiting > 0 and not mailShown and not open and not visiting and not inTutorial and not Placement.active() and not Picking.active() and os.clock() - startedAt > 20 then
			mailShown = true
			openPanel("gifts")
		end
		local claim = store.claimable(s)
		goalBadge.Visible = claim > 0
		Ui.setText(goalBadgeText, tostring(claim))
		-- Collect All: the ring and bolt grey while it recharges, else a count of jobs ready.
		local left = store.COLLECT_ALL_MS - (now() - lastCollect)
		local ready = Jobs.ready()
		local state = if left > 0 then `cool{math.ceil(left / 1000)}` else `ready{ready}`
		if state ~= lastCollectState then
			lastCollectState = state
			local cooling = left > 0
			collect.BackgroundColor3 = if cooling then Color3.fromHex("#90a4ae") else Color3.fromHex("#ffca28")
			local ig = inner:FindFirstChildOfClass("UIGradient")
			if ig then
				ig.Color = if cooling
					then Ui.seq("#eceff1", "#b0bec5")
					else ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex("#ffe97a")), ColorSequenceKeypoint.new(0.6, Color3.fromHex("#ffc21a")), ColorSequenceKeypoint.new(1, Color3.fromHex("#f39b00")) })
			end
			for _, p in bolt:GetDescendants() do
				if p:IsA("Frame") then
					p.BackgroundTransparency = if cooling then 0.55 else 0
				end
			end
			coolChip.Visible = cooling
			Ui.setText(coolText, `{math.ceil(left / 1000)}s`)
			readyBadge.Visible = not cooling and ready > 0
			Ui.setText(readyText, tostring(ready))
		end
		local editing = Placement.active()
		-- Before they've picked a plot (Popups/Claim) there's no town to play yet.
		local picking = Picking.active()
		root.Visible = not picking
		bar.Visible = not editing and not visiting and not picking and not underMenu[bar]
		setShown(race, not editing and not visiting and not picking and on("race"))
		setShown(dock, not editing and not visiting and not picking and on("gems"))
		setShown(walk, not editing and not picking and on("views"))
		callAllowed = not editing and not picking and not inTutorial
		paintCall()
		-- Building tools need the bird's-eye view (the web's FreeCam turns off out of play mode).
		if editing and TownCamera.isFree() then
			TownCamera.setFree(false)
		end
		setShown(cam, not editing and not picking and on("views") and not TownCamera.isWalking())
		-- Screenshot mode and Save picture come with the free camera, as on the web.
		setShown(shotDock, wants(cam) and TownCamera.isFree() and not inTutorial)
		-- (A crew invite, or being in a crew, brings SOCIAL out before level 2: a level 1 driver who
		-- missed the invite's card had no way back to it, or to the crew they'd joined.)
		socialButton.Visible = on("social") or (not inTutorial and (crewAsks > 0 or Players.LocalPlayer:GetAttribute("InCrew") == true))
		chatButton.Visible = on("social") and Players.LocalPlayer:GetAttribute("CanChat") == true
	end

	-- ── Menus over the HUD ─────────────────────────────────────────────────────────────────────
	-- On a phone a menu's sheet reaches over the level dial, the counters, the bottom buttons and the top-right
	-- keys, and their edges peeked out round it (Kegan: no overlapping containers, ever). While a
	-- menu is open, every HUD piece its sheet touches steps aside, whole (half a row of keys looks
	-- broken), and comes back when it closes: the corner blocks, the bottom bar, the button column,
	-- the bells, the city minimap and the top-centre cards (quest, Grand Prix, lap), whoever made
	-- them. Pieces clear of the sheet stay, and a tap on one still goes straight to it
	-- (Ui.keyUnder skips hidden keys). A full-screen page (the Cars garage and Crate Depot) covers
	-- them all. Audit: tools/emulate/clicks.luau OVERLAPS=1.
	-- Where the open menu's sheet comes to rest (not where its pop-in has it this frame), on screen.
	-- The menu up now: the HUD's own (openPanel), or a sheet another screen put on Root itself (the
	-- Warp pad's picker, the full city map).
	local function overMenu(): Instance?
		if open and open.Parent then
			return open
		end
		for _, c in root:GetChildren() do
			if c:IsA("GuiButton") and c.Visible and c.Name ~= "Popup" and c.Size.X.Scale >= 1 and c.Size.Y.Scale >= 1 then
				for _, k in c:GetChildren() do
					-- (Or one level down, in its pop-in holder while it moves.)
					if k:GetAttribute("MotionSheet") or k:FindFirstChildWhichIsA("GuiObject") and (k:FindFirstChildWhichIsA("GuiObject") :: any):GetAttribute("MotionSheet") then
						return c
					end
				end
			end
		end
		return nil
	end
	local function sheetBox(): (Vector2?, Vector2?)
		local menu = overMenu()
		if not menu then
			return nil, nil
		end
		-- (The sheet is the menu's own, in its pop-in holder while it moves, or one level down in
		-- a menu that swaps panels in a holder of its own, as Rusty's Rescue.)
		local function find(o: Instance, depth: number): GuiObject?
			for _, c in o:GetChildren() do
				if c:GetAttribute("MotionSheet") then
					return c :: GuiObject
				end
			end
			if depth > 0 then
				for _, c in o:GetChildren() do
					if c:IsA("GuiObject") then
						local found = find(c, depth - 1)
						if found then
							return found
						end
					end
				end
			end
			return nil
		end
		-- A page that fills the screen itself (the Cars garage, whose Crate Depot tab is see-through
		-- to its 3D room, so the HUD showed through it): the whole screen.
		for _, c in menu:GetChildren() do
			-- (Not a sheet's screen-sized pop-in holder, Motion's MotionGroup.)
			if c:IsA("GuiObject") and c.Name ~= "MotionGroup" and c.Visible and c.Size.X.Scale >= 1 and c.Size.Y.Scale >= 1 and c.Size.X.Offset >= 0 and c.Size.Y.Offset >= 0 then
				return root.AbsolutePosition, root.AbsoluteSize
			end
		end
		local sheet = find(menu, 2)
		if not sheet then
			return nil, nil
		end
		-- (The backdrop it sits in is the whole of Root, in the HUD's units.)
		local W, H = root.Size.X.Offset, root.Size.Y.Offset
		local w = W * sheet.Size.X.Scale + sheet.Size.X.Offset
		local h = H * sheet.Size.Y.Scale + sheet.Size.Y.Offset
		local limit = sheet:FindFirstChildOfClass("UISizeConstraint")
		if limit then
			w = math.clamp(w, limit.MinSize.X, limit.MaxSize.X)
			h = math.clamp(h, limit.MinSize.Y, limit.MaxSize.Y)
		end
		local x = W * sheet.Position.X.Scale + sheet.Position.X.Offset - w * sheet.AnchorPoint.X
		local y = H * sheet.Position.Y.Scale + sheet.Position.Y.Offset - h * sheet.AnchorPoint.Y
		-- A little round it for its outline and drop shadow.
		local s = scale.Scale
		return root.AbsolutePosition + Vector2.new(x - 8, y - 8) * s, Vector2.new(w + 16, h + 18) * s
	end
	local function touches(g: GuiObject, at: Vector2, size: Vector2): boolean
		-- (A pill sitting just over the sheet's top edge reads as stuck to it: a town timer on Kegan's
		-- phone, 2026-12-28. The corners' own pieces keep to the sheet's edge.)
		if g.Parent == root then
			local more = 8 * scale.Scale
			at -= Vector2.new(0, more)
			size += Vector2.new(0, more)
		end
		local pieces: { GuiObject } = {}
		for _, c in g:GetChildren() do
			if c:IsA("GuiObject") and c.Visible then
				table.insert(pieces, c)
			end
		end
		if #pieces == 0 then
			pieces = { g }
		end
		for _, c in pieces do
			local p, z = c.AbsolutePosition, c.AbsoluteSize
			if z.X > 0 and z.Y > 0 and p.X < at.X + size.X and p.X + z.X > at.X and p.Y < at.Y + size.Y and p.Y + z.Y > at.Y then
				return true
			end
		end
		return false
	end
	-- (Bar and fuel are shown by refresh's own rules, which keep them hidden while underMenu.)
	local ruled: { [GuiObject]: boolean } = { [bar] = true, [fuelButton] = true, [fuelSub] = true }
	-- Root's own layers that never step aside: menus and pop-ups themselves, the toasts (they move
	-- to the bottom under a menu), the tutorial's card and tips (they point into menus), the admin
	-- fly bar, and passing reward sparkles.
	local KEEP: { [string]: boolean } = {
		Panel = true, Popup = true, Toasts = true, Left = true, Right = true,
		Tutorial = true, Tip = true, Fly = true,
		Sparkle = true, Gain = true,
	}
	-- What a menu can cover: every piece of the top corners and every layer on Root but those.
	local function coverable(): { GuiObject }
		local out: { GuiObject } = {}
		for _, side in { left, right } do
			for _, c in side:GetChildren() do
				if c:IsA("GuiObject") and not KEEP[c.Name] then
					table.insert(out, c)
				end
			end
		end
		for _, c in root:GetChildren() do
			if c:IsA("GuiObject") and not KEEP[c.Name] and not (c.Size.X.Scale >= 1 and c.Size.Y.Scale >= 1) then
				table.insert(out, c)
			end
		end
		return out
	end
	-- What a covered piece wants once the menu's gone: whatever its own code set it to meanwhile
	-- (a bell that rang, a quest card that finished), held hidden till then.
	local holds: { [GuiObject]: RBXScriptConnection } = {}
	-- (Our own hides still to come through the signal, which can arrive a moment later: deferred.)
	local ours: { [GuiObject]: number } = {}
	local function hideNow(g: GuiObject)
		ours[g] = (ours[g] or 0) + 1
		g.Visible = false
	end
	local function hide(g: GuiObject)
		if underMenu[g] then
			return
		end
		underMenu[g] = true
		-- (Still a corner block for the top-centre stack while it's only away for a menu.)
		g:SetAttribute("MenuHidden", true)
		if ruled[g] then
			g.Visible = false
			return
		end
		wanted[g] = true
		holds[g] = g:GetPropertyChangedSignal("Visible"):Connect(function()
			if not underMenu[g] then
				return
			end
			if g.Visible then
				wanted[g] = true
				hideNow(g)
			elseif (ours[g] or 0) > 0 then
				ours[g] -= 1
			else
				wanted[g] = false
			end
		end)
		hideNow(g)
	end
	-- ── Phone drive mode ──────────────────────────────────────────────────────────────────────
	-- In a car on a touch screen the road comes first (Kegan, 2026-12-20: the buttons took the
	-- whole screen): the town's buttons step aside as they do under a menu, leaving the level dial
	-- (the menu), the counters, the goal tracker and the cards other screens put up; BOOST, DRIFT
	-- and EXIT sit under the right thumb (client/GetIn). All of it comes back on getting out.
	local DRIVE_HIDE: { [string]: boolean } = {
		Keys = true, Fuel = true, FuelSub = true,
		BottomBar = true, Race = true, Walk = true, FreeCam = true, CallCar = true, Dock = true,
		GiftBell = true, RaceBell = true, Warp = true, ShotDock = true,
		TownName = true, MyCars = true,
	}
	-- Driving on a computer: the bottom dock (SHOP, CARS, EDIT, STORE...) is for the town and
	-- sat over the road the whole drive (laptop new-player run, 2026-12-21). It comes back on
	-- getting out; the keys, counters and goal stay.
	-- The right-hand column keeps only RACE and the Drive / My Town tile too (Kegan, 2026-12-26:
	-- the screen is getting crowded; his pick of the tidy-up ideas): Goals and Collect, free cam,
	-- Warp, the photo dock and Your cars come back on getting out.
	local DESK_DRIVE_HIDE: { [string]: boolean } = {
		BottomBar = true,
		Dock = true, FreeCam = true, Warp = true, ShotDock = true, CallCar = true,
	}
	local function deskDrive(): boolean
		return not UserInputService.TouchEnabled
			and Players.LocalPlayer:GetAttribute("Driving") == true
			and TownCamera.isWalking()
			and not TownCamera.isPaused()
	end
	local function phoneDrive(): boolean
		return UserInputService.TouchEnabled
			and Players.LocalPlayer:GetAttribute("Driving") == true
			and TownCamera.isWalking()
			and not TownCamera.isPaused()
	end
	-- Racing on a phone (client/RaceLock: free laps, a time trial, the Grand Prix): only the race
	-- itself stays (lap card, LEAVE RACE, BOOST/DRIFT, the level dial for the menu). Kegan,
	-- 2026-12-21: the race screen was "incredibly busy" with coins, the event pill, the goal
	-- tracker and the minimap all up too.
	local RACE_HIDE: { [string]: boolean } = {
		Pills = true, HubEventPill = true, GoalTracker = true, CityMinimap = true,
	}
	local function phoneRace(): boolean
		return phoneDrive() and RaceLock.active()
	end
	-- Exploring a secret place (the Catacombs, the sewer, the ice cave: their clients set the
	-- player's Exploring<Place> attribute while you're inside): the town's own buttons, its name and
	-- goal step aside too (Kegan, 2026-12-21: a cleaner screen while exploring), leaving the menu
	-- dial, the counters, toasts and the quest cards.
	local EXPLORE_HIDE: { [string]: boolean } = {
		Keys = true, Fuel = true, FuelSub = true, GoalTracker = true, CollectAll = true, RobuxStore = true,
		BottomBar = true, Race = true, Walk = true, FreeCam = true, CallCar = true, Dock = true,
		GiftBell = true, RaceBell = true, ShotDock = true, TrophySlot = true, Trophies = true,
		TownName = true, MyCars = true,
		-- (The Hub's hourly event pill too: a Snowball Fight call down in the Catacombs was only
		-- clutter, Studio phone check 2026-12-21.)
		HubEventPill = true,
	}
	-- Out in the world (on foot or driving, any screen): the town's name and MY CARS are for the
	-- view over your town. Out there they read "MY TOWN" at the Hub and in Velora and, with the
	-- goal card, stacked four deep over the Hub's signs (new-player play-through, 2026-12-21).
	local WORLD_HIDE: { [string]: boolean } = {
		TownName = true, MyCars = true,
	}
	local function outInWorld(): boolean
		return TownCamera.isWalking() and not TownCamera.isPaused()
	end
	local function worldHide()
		for _, c in center:GetChildren() do
			if c:IsA("GuiObject") and WORLD_HIDE[c.Name] and not underMenu[c] then
				local was = c.Visible
				hide(c)
				c:SetAttribute("DriveHidden", true)
				if not ruled[c] then
					wanted[c] = was
				end
			end
		end
	end
	-- In a race on any screen: the goal ("Build Rusty's Rescue") waits till it's over.
	local function raceHide()
		local goal = center:FindFirstChild("GoalTracker")
		if goal and goal:IsA("GuiObject") and not underMenu[goal] then
			local was = goal.Visible
			hide(goal)
			goal:SetAttribute("DriveHidden", true)
			if not ruled[goal] then
				wanted[goal] = was
			end
		end
	end
	local exploring = Exploring.active
	local function driveHide()
		local racing = phoneRace()
		for _, holder in { left, right, root, center } do
			for _, c in holder:GetChildren() do
				if c:IsA("GuiObject") and (DRIVE_HIDE[c.Name] or (racing and RACE_HIDE[c.Name])) and not underMenu[c] then
					local was = c.Visible
					hide(c)
					-- (Away for the whole drive: the top-centre stack moves up past it.)
					c:SetAttribute("DriveHidden", true)
					if not ruled[c] then
						wanted[c] = was
					end
				end
			end
		end
	end
	local function deskDriveHide()
		for _, c in root:GetChildren() do
			if c:IsA("GuiObject") and DESK_DRIVE_HIDE[c.Name] and not underMenu[c] then
				local was = c.Visible
				hide(c)
				c:SetAttribute("DriveHidden", true)
				if not ruled[c] then
					wanted[c] = was
				end
			end
		end
	end
	local function exploreHide()
		for _, holder in { left, right, root, center } do
			for _, c in holder:GetChildren() do
				if c:IsA("GuiObject") and EXPLORE_HIDE[c.Name] and not underMenu[c] then
					local was = c.Visible
					hide(c)
					c:SetAttribute("DriveHidden", true)
					if not ruled[c] then
						wanted[c] = was
					end
				end
			end
		end
	end
	local coverKey = ""
	-- The open menu, for client/MenuTouch (Roblox's touch controls step aside under it).
	local openRef = Ui.new("ObjectValue", { Name = "OpenMenu", Parent = gui })
	coverHud = function()
		local shown = if typeof(open) == "Instance" and (open :: Instance).Parent then open :: Instance else nil
		-- (pcall: the preview emulator can't set a Ref to nothing.)
		pcall(function()
			if openRef.Value ~= shown then
				openRef.Value = shown
			end
		end)
		local at, size = sheetBox()
		-- (The keys' drop-down card, client/KeyGroups, reaches over what's under it as a menu does.)
		if not at and ctx.keyMenu then
			at, size = ctx.keyMenu()
		end
		local key = if at and size then `{math.round(at.X)},{math.round(at.Y)},{math.round(size.X)},{math.round(size.Y)}` else ""
		local drive = phoneDrive()
		if drive then
			key ..= if phoneRace() then "|race" else "|drive"
		end
		local desk = deskDrive()
		if desk then
			key ..= "|desk"
		end
		local racing = RaceLock.active()
		if racing then
			key ..= "|racing"
		end
		local explore = exploring()
		if explore then
			key ..= "|explore"
		end
		local world = outInWorld()
		if world then
			key ..= "|world"
		end
		if key ~= coverKey then
			coverKey = key
			-- Everything back first (another menu, or none), then hide what this one touches.
			local back = false
			for g in underMenu do
				underMenu[g] = nil
				back = true
				local hold = holds[g]
				if hold then
					hold:Disconnect()
					holds[g] = nil
				end
				if not ruled[g] and g.Parent then
					g.Visible = wanted[g] ~= false
				end
				g:SetAttribute("DriveHidden", nil)
				g:SetAttribute("MenuHidden", nil)
				wanted[g] = nil
				ours[g] = nil
			end
			if back then
				refresh()
			end
		end
		if drive then
			driveHide()
		end
		if desk then
			deskDriveHide()
		end
		if racing then
			raceHide()
		end
		if explore then
			exploreHide()
		end
		if world then
			worldHide()
		end
		-- (client/RacewayHud lays the top-centre stack out again when this changes.)
		local mode = (if drive then (if phoneRace() then "race" else "drive") else "") .. (if explore then "explore" else "")
		if root:GetAttribute("DriveMode") ~= mode then
			root:SetAttribute("DriveMode", mode)
		end
		if not (at and size) then
			return
		end
		-- (A menu folds the phone's second row of keys away.)
		keysMore.Visible = false
		-- (Looked at every time, not only when the menu moves: a card can turn up under an open menu.)
		local columnHit = false
		local inColumn: { [string]: boolean } = { [race.Name] = true }
		for _, it in column do
			inColumn[it.frame.Name] = true
		end
		for _, g in coverable() do
			if not underMenu[g] and g.Visible and touches(g, at, size) then
				if inColumn[g.Name] and g.Parent == root then
					columnHit = true
				else
					hide(g)
				end
			end
		end
		-- The button column steps aside as one: one tile gone would close its gap and slide the
		-- rest under the sheet.
		if columnHit then
			hide(race)
			for _, it in column do
				if it.frame.Visible then
					hide(it.frame)
				end
			end
		end
	end

	-- Getting in and out of a car switches phone drive mode at once.
	Players.LocalPlayer:GetAttributeChangedSignal("Driving"):Connect(function()
		task.defer(coverHud)
	end)
	-- So does a race starting or ending.
	RaceLock.onChange(function()
		task.defer(coverHud)
	end)
	for _, a in Exploring.ATTRS do
		Players.LocalPlayer:GetAttributeChangedSignal(a):Connect(function()
			task.defer(coverHud)
		end)
	end
	TownCamera.onWalking(function()
		task.defer(coverHud)
	end)

	-- A crew invite arriving, or joining or leaving a crew, shows on SOCIAL at once.
	for _, a in { "CrewInvites", "InCrew" } do
		Players.LocalPlayer:GetAttributeChangedSignal(a):Connect(function()
			task.defer(refresh)
		end)
	end
	Remote.changed:Connect(function(snap)
		refresh()
		for _, text in snap.toasts do
			toast(text)
		end
		if snap.need and ((snap.need.missing or 0) > 0 or snap.need.res == "level") then
			openPanel("need", snap.need)
		end
		if snap.panel and snap.panel ~= "need" then
			openPanel(snap.panel, snap.upgrading)
		end
	end)
	Remote.failed:Connect(toast)
	Juice.released:Connect(refresh)
	Placement.onChange(function()
		refresh()
		Jobs.refresh()
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			refresh()
			if open then
				KeyGroups.close()
			end
			foldKeys()
			-- (A menu that closed some other way, or moved for the top bar.)
			coverHud()
		end
	end)
	if Remote.last then
		refresh()
	end
	Jobs.start(gui)
	-- (Only the ones with a start: a shared card module in the folder, like Popups/Jackpot, has
	-- none, and task.spawn(nil) stopped the HUD's start here.)
	for _, p in POPUPS do
		if type(p) == "table" and type(p.start) == "function" then
			task.spawn(p.start, ctx)
		end
	end
	return { gui = gui, root = root, openPanel = openPanel, toast = toast, ctx = ctx }
end

return Hud
