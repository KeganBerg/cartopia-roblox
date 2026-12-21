--!strict
-- Picking a plot in the shared world (server/World): a new arrival sees an illustrated map of it,
-- free plots with "for sale" signs and built ones with their owner, the best free plot picked to
-- start with (next to a friend's town, else nearest the hub). Tapping a plot picks it; one big
-- button builds the town there, with confetti, and the view drops down over it.
--
-- Shown while the player's NeedsPlot attribute is set (the server sets it when they join).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local TownCamera = require(script.Parent.Parent.TownCamera)
local Motion = require(script.Parent.Parent.Motion)
local Icons = require(script.Parent.Parent.Icons)
local Preload = require(script.Parent.Parent.Preload)
local Picking = require(script.Parent.Parent.Picking)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Pictures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pictures")) :: any
-- The plot map's picture (generated; ids 0 until uploaded, when the drawn board stands in).
local Art = (function()
	local m = ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("PlotMapArt")
	if m and m:IsA("ModuleScript") then
		local ok, v = pcall(require, m)
		if ok then
			return v :: any
		end
	end
	return nil
end)()

local Claim = {}

function Claim.start(ctx: any)
	local me = Players.LocalPlayer
	local shown: { Instance } = {}
	local busy = false

	local function clear()
		for _, inst in shown do
			inst:Destroy()
		end
		shown = {}
		pcall(function()
			RunService:Set3dRenderingEnabled(true)
		end)
	end

	local note: TextLabel? = nil -- the card's second line, which counts the town in
	local NOTE = "Your neighbours can drive over to see it"

	-- This player's town folder (server/TownView), once it has reached this device.
	local function myTown(): Instance?
		local towns = workspace:FindFirstChild("Towns")
		if towns then
			for _, f in towns:GetChildren() do
				if f:GetAttribute("Owner") == me.UserId then
					return f
				end
			end
		end
		return nil
	end

	-- Waits (at most ARRIVE seconds) for the new town to be on this device and drawable, counting
	-- it in on the card's second line.
	local ARRIVE = 12
	local function arrive()
		local stop = os.clock() + ARRIVE
		local function say(p: number)
			local label = note
			if label then
				for _, name in { "BestTag", "Free" } do
					local tag = label.Parent and label.Parent:FindFirstChild(name)
					if tag and tag:IsA("GuiObject") then
						tag.Visible = false
					end
				end
				label.TextSize = math.min(label.TextSize, 26)
				label.Text = `Building your town… {math.floor(math.clamp(p, 0, 1) * 100)}%`
			end
		end
		say(0)
		local town = myTown()
		while not town and os.clock() < stop do
			task.wait(0.1)
			town = myTown()
		end
		if not town then
			return
		end
		local origin = town:GetAttribute("Origin")
		if typeof(origin) == "Vector3" and workspace.StreamingEnabled then
			say(0.1)
			pcall(function()
				me:RequestStreamAroundAsync(origin, math.max(1, math.min(6, stop - os.clock())))
			end)
		end
		say(0.3)
		Preload.run({ town, workspace:FindFirstChild("Countryside") }, math.max(0, stop - os.clock()), function(done, total)
			say(0.3 + 0.7 * done / total)
		end)
		say(1)
	end

	local function claimNow(i: number?): boolean
		if busy then
			return false
		end
		busy = true
		-- In a server that's only just started the town waits for its 3D shapes (server claim):
		-- the banner counts them in meanwhile.
		local waiting = true
		task.spawn(function()
			while waiting and workspace:GetAttribute("ShapesReady") ~= true do
				local total = workspace:GetAttribute("ShapesTotal") :: number?
				local done = workspace:GetAttribute("ShapesLoaded") :: number?
				local label = note
				if label and total and done and total > 0 then
					for _, name in { "BestTag", "Free" } do
						local tag = label.Parent and label.Parent:FindFirstChild(name)
						if tag and tag:IsA("GuiObject") then
							tag.Visible = false
						end
					end
					label.TextSize = math.min(label.TextSize, 26)
					label.Text = `Building your town… {math.floor(100 * done / total)}%`
				end
				task.wait(0.2)
			end
		end)
		local ok = Remote.social("claim", i)
		waiting = false
		if ok then
			-- The map stays up (3D still off) while the new town reaches this device: its parts
			-- streamed in round it and its meshes and textures downloaded. Shown at once, the far
			-- half of the town was bare grey ground and dark shadows for several seconds.
			arrive()
		end
		local label = note
		if label then
			label.Text = NOTE
			for _, name in { "BestTag", "Free" } do
				local tag = label.Parent and label.Parent:FindFirstChild(name)
				if tag and tag:IsA("GuiObject") then
					tag.Visible = true
				end
			end
		end
		busy = false
		if ok then
			clear()
			Picking.set(false)
			TownCamera.setPaused(false)
			TownCamera.setOverview(false)
			ctx.toast("Welcome to your plot! Your town is built.")
		end
		return ok == true
	end

	-- The map: an illustrated picture of the shared world drawn in the screen itself, not the 3D
	-- world seen from far above (from thousands of studs back Roblox stops drawing the world on
	-- slower devices). The 3D world is switched off meanwhile, so the picker costs next to nothing.
	-- Tap a plot to pick it (the best one is picked to start with), then one big button builds there.
	local C = {
		sky = Color3.fromHex("#9fd8ff"),
		field = Color3.fromHex("#9bb54d"),
		board = Color3.fromHex("#86b04a"),
		edge = Color3.fromHex("#5d7a26"),
		lawn = Color3.fromHex("#c8de72"),
		lawnEdge = Color3.fromHex("#7f9a35"),
		taken = Color3.fromHex("#f1dfb0"),
		road = Color3.fromHex("#6f7781"),
		dash = Color3.fromHex("#ffd54f"),
		plaza = Color3.fromHex("#efe6d2"),
		water = Color3.fromHex("#5cc3f2"),
		pick = Color3.fromHex("#ffffff"),
		gold = Color3.fromHex("#ffc928"),
	}
	local TREES = { "#4f8f2e", "#6aa83a", "#3f7a2a", "#e0892f", "#c9552d" }
	local ROOFS = { "#e2574c", "#3f8ae0", "#f2a93b", "#8e5cc7", "#38a88a", "#e06aa0" }
	local friends: { [number]: boolean } = {}
	local friendsAsked = false
	local picked: number? = nil

	local function threeD(on: boolean)
		pcall(function()
			RunService:Set3dRenderingEnabled(on)
		end)
	end

	-- A burst of paper over the screen when a town is claimed.
	local function confetti()
		local gui = Ui.new("ScreenGui", { Name = "ClaimConfetti", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 50, Parent = me:WaitForChild("PlayerGui") })
		local cam = workspace.CurrentCamera
		local w = if cam then cam.ViewportSize.X else 1280
		local h = if cam then cam.ViewportSize.Y else 800
		local rng = Random.new()
		for n = 1, 46 do
			local size = rng:NextInteger(7, 13)
			local bit = Ui.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(w / 2 + rng:NextNumber(-80, 80), h * 0.55),
				Size = UDim2.fromOffset(size, size * rng:NextNumber(0.4, 1)),
				Rotation = rng:NextNumber(0, 360),
				BorderSizePixel = 0,
				BackgroundColor3 = Color3.fromHex(ROOFS[1 + n % #ROOFS]),
				Parent = gui,
			})
			local x = w / 2 + rng:NextNumber(-w * 0.45, w * 0.45)
			local up = h * rng:NextNumber(0.05, 0.35)
			Motion.tween(bit, 0.45, { Position = UDim2.fromOffset(x, up) }, "Quad", "Out")
			task.delay(0.45, function()
				if bit.Parent then
					Motion.tween(bit, 1.4, { Position = UDim2.fromOffset(x + rng:NextNumber(-60, 60), h + 30), Rotation = bit.Rotation + rng:NextNumber(-360, 360) }, "Quad", "In")
				end
			end)
		end
		task.delay(2.2, function()
			gui:Destroy()
		end)
	end

	local draw: () -> ()

	-- Plot numbers as players read them on the map: row by row down it, left to right in each row
	-- (the map is turned as shared/Places.mapXY is, Meridian to the right). The fly-over, the map
	-- and the card all use these. Filled in by draw.
	local plotNo: { [number]: number } = {}
	local function number(lots: { any })
		local R = math.sqrt(0.5)
		local list = table.clone(lots)
		local function key(l: any): (number, number)
			local x, z = l.o.X, l.o.Z
			return math.floor((R * x - R * z) / 100 + 0.5), -R * x - R * z
		end
		table.sort(list, function(a, b)
			local ra, ca = key(a)
			local rb, cb = key(b)
			if ra ~= rb then
				return ra < rb
			end
			return ca < cb
		end)
		table.clear(plotNo)
		for n, l in list do
			plotNo[l.i] = n
		end
	end
	local function plotName(i: number): string
		return `Plot {plotNo[i] or (i + 1)}`
	end

	local function claimPicked(i: number?)
		task.spawn(function()
			local ok = claimNow(i)
			if ok then
				confetti()
			end
		end)
	end

	-- ── The fly-over picker (the first thing a new player sees) ──────────────────────────────
	-- Hit games drop you into the real world straight away and point at the next step in it, so
	-- the camera glides low over the real town world to the best free plot and circles it, a gold
	-- beacon rises from it, and big arrows fly from one free plot to the next. One tap on the big
	-- button builds there. The camera stays close (about 650 studs back): from much further a slow
	-- computer's automatic quality stops drawing the world (the old black overview). A Map button
	-- opens the flat board (below) for the whole picture.
	local mode = "fly" -- or "map"
	local camAt: Vector3? = nil -- where the camera looks; glides to the picked plot
	local yaw = math.rad(35)
	local GROUND = -0.9 -- the meadow's top (server/World GROUND_TOP)
	local GOLD = Color3.fromHex("#ffc928")

	local RING_R = 72 -- the gold ring round the beacon's foot
	local RING_N = 18
	local TAG_Y = 186 -- the FREE PLOT tag floats just over the beam's top (170)

	-- The beacon: a slim column of light with a brighter core, a ring of gold dashes on the lawn
	-- round its foot (it turns slowly), and a gold tag over the top. A flat glowing disc read as a
	-- blurry blob and the see-through "hologram" houses as glitches (Kegan, 2026-12-09), so they're
	-- gone; the tag sits above the beam instead of across it.
	local function beacon(parent: Instance, at: Vector3, isBest: boolean, label: string): (BasePart, BillboardGui, { BasePart })
		local function bare(p: BasePart)
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Material = Enum.Material.Neon
			p.Color = GOLD
			p.Parent = parent
		end
		local up = CFrame.new(at + Vector3.new(0, GROUND + 85, 0)) * CFrame.Angles(0, 0, math.rad(90))
		local beam = Instance.new("Part")
		beam.Name = "Beam"
		beam.Shape = Enum.PartType.Cylinder
		beam.Size = Vector3.new(170, 26, 26)
		beam.CFrame = up
		beam.Transparency = 0.7
		bare(beam)
		local core = Instance.new("Part")
		core.Name = "Core"
		core.Shape = Enum.PartType.Cylinder
		core.Size = Vector3.new(170, 8, 8)
		core.CFrame = up
		core.Transparency = 0.25
		bare(core)
		core.Color = Color3.fromHex("#fff3b0")
		-- (Their bottoms at 1.4 over the meadow, 1.1 clear of the free plot's lawn: no flicker.)
		local dashes = {}
		for _ = 1, RING_N do
			local d = Instance.new("Part")
			d.Name = "Dash"
			d.Size = Vector3.new(6, 0.8, RING_R * 2 * math.pi / RING_N * 0.6)
			bare(d)
			d.Transparency = 0.1
			table.insert(dashes, d)
		end
		-- A chunky gold tag floating over it. It hangs off its own unturned, invisible anchor right
		-- over the plot's middle: on the beam (a cylinder laid on its side to stand up) its "up"
		-- offset was turned sideways with the beam, so the tag floated off the plot and circled the
		-- beam as the camera went round (Kegan, 2026-12-09).
		local anchor = Instance.new("Part")
		anchor.Name = "TagAnchor"
		anchor.Size = Vector3.new(1, 1, 1)
		anchor.CFrame = CFrame.new(at + Vector3.new(0, GROUND + TAG_Y, 0))
		bare(anchor)
		anchor.Transparency = 1
		local tag = Instance.new("BillboardGui")
		tag.Name = "Tag"
		tag.Size = UDim2.fromOffset(150, 48)
		tag.AlwaysOnTop = true
		tag.LightInfluence = 0
		tag.MaxDistance = 3000
		tag.Adornee = anchor
		tag.Parent = anchor
		local base = Ui.new("Frame", { Name = "Base", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundColor3 = Color3.fromHex("#c98a00"), BorderSizePixel = 0, Parent = tag }, { Ui.corner(999), Ui.stroke(3, Color3.fromHex("#5c3d00")) })
		local face = Ui.new("Frame", { Name = "Face", Position = UDim2.fromOffset(0, -4), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = base }, { Ui.corner(999), Ui.stroke(3, Color3.fromHex("#5c3d00")), Ui.gradient("#fff09a", "#ffb800") })
		Ui.text({ Text = if isBest then "BEST SPOT" else label, TextSize = 20, TextColor3 = Color3.fromHex("#4a2f00"), Size = UDim2.fromScale(1, 1), Parent = face })
		return beam, tag, dashes
	end

	-- Lays the ring's dashes round `at`, turned by `spin` (radians).
	local function placeRing(dashes: { BasePart }, at: Vector3, spin: number)
		for k, d in dashes do
			local a = spin + (k - 1) / #dashes * math.pi * 2
			d.CFrame = CFrame.new(at + Vector3.new(math.cos(a) * RING_R, GROUND + 1.8, math.sin(a) * RING_R)) * CFrame.Angles(0, -a, 0)
		end
	end

	local function drawFly(lots: { any }, best: any, sel: any, friendNear: (any) -> any?, pitch: number)
		threeD(true)
		TownCamera.setPaused(true, true)
		local hudGui = ctx.gui :: any
		local gui = Ui.new("ScreenGui", {
			Name = "PlotPicker",
			IgnoreGuiInset = true,
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = (if hudGui and hudGui:IsA("ScreenGui") then hudGui.DisplayOrder else 0) - 1,
			Parent = me:WaitForChild("PlayerGui"),
		}) :: ScreenGui
		table.insert(shown, gui)
		local folder = Instance.new("Folder")
		folder.Name = "ClaimBeacon"
		folder.Parent = workspace
		table.insert(shown, folder)

		-- The free plots in the order the arrows step through them: the best first, then nearest
		-- the hub outwards.
		local free = {}
		for _, l in lots do
			if l.free then
				table.insert(free, l)
			end
		end
		table.sort(free, function(a, b)
			if best and a.i == best.i then
				return true
			elseif best and b.i == best.i then
				return false
			end
			local da, db = a.o.Magnitude, b.o.Magnitude
			if math.abs(da - db) > 1 then
				return da < db
			end
			return a.i < b.i
		end)
		local at = 1
		for n, l in free do
			if sel and l.i == sel.i then
				at = n
			end
		end

		-- Sizes: the HUD's scale for the margins, and as much of the card's full size as the screen
		-- has room for (a phone keeps it big and readable).
		local cam = workspace.CurrentCamera
		local view = gui.AbsoluteSize
		if (view.X < 2 or view.Y < 2) and cam then
			view = cam.ViewportSize
		end
		local hs = math.clamp(math.min(view.X / 1280, view.Y / 800), 0.55, 1)
		-- (Tall enough for the same 22 gap under See the map as over it: at 242 it sat on the
		-- card's bottom edge and read as cut off on a phone, 2026-12-21.)
		local CARD_W, CARD_H = 384, 256
		-- A short, wide screen (a phone held sideways) has the card down the right; others along
		-- the foot.
		local side = view.X > view.Y * 1.3 and view.Y < 640
		local cs = if side
			then math.clamp(math.min((view.Y - 24) / CARD_H, view.X * 0.45 / CARD_W, 1), 0.5, 1)
			else math.clamp(math.min((view.X - 24) / CARD_W, view.Y * 0.5 / CARD_H, 1), 0.5, 1)
		local foot = 14 * hs

		-- The world round the picked plot streamed in: the player stands at the hub, and a plot
		-- out past the streaming radius was drawn black (nothing there yet, and at night no sky).
		-- The server keeps it streaming round this plot while they look ("peek"), and the loading
		-- screen (first/Loading) streams round it too before it lifts (PeekAt).
		if sel and workspace.StreamingEnabled then
			local at = sel.o
			me:SetAttribute("PeekAt", at)
			local i = sel.i
			task.spawn(function()
				pcall(function()
					me:RequestStreamAroundAsync(at, 5)
				end)
				pcall(Remote.social, "peek", i)
			end)
		end
		-- The beacon over the picked plot, bobbing and pulsing.
		local beam: BasePart? = nil
		local tag: BillboardGui? = nil
		local dashes: { BasePart } = {}
		if sel then
			local isBest = best ~= nil and sel.i == best.i
			beam, tag, dashes = beacon(folder, sel.o, isBest, "FREE PLOT")
			placeRing(dashes, sel.o, 0)
		end

		-- The camera: circles the picked plot slowly; after an arrow it glides over to the next.
		Motion.loop(gui, function(t: number, dt: number)
			local c = workspace.CurrentCamera
			if not c or not sel then
				return
			end
			local target = sel.o + Vector3.new(0, GROUND, 0)
			if camAt == nil or Motion.reduced() then
				camAt = target
			else
				camAt = (camAt :: Vector3):Lerp(target, 1 - math.exp(-dt * 3.2))
			end
			yaw += dt * 0.12
			local off = Vector3.new(math.sin(yaw) * 520, 390, math.cos(yaw) * 520)
			c.CameraType = Enum.CameraType.Scriptable
			-- A tall phone sees a narrow slice: a wider lens keeps the whole plot in.
			local vp = c.ViewportSize
			local fov = if vp.X < vp.Y then 72 else 50
			c.FieldOfView = fov
			local look = camAt :: Vector3
			-- Turned so the plot sits in the clear space beside the card (short, wide screens) or
			-- above it (the rest).
			local cf = CFrame.lookAt(look + off, look + Vector3.new(0, 40, 0))
			if side then
				local hfov = 2 * math.atan(math.tan(math.rad(fov / 2)) * vp.X / math.max(1, vp.Y))
				local frac = math.clamp((CARD_W * cs + 24) / math.max(1, vp.X), 0, 0.6)
				cf *= CFrame.Angles(0, -hfov * frac / 2, 0)
			else
				local frac = math.clamp(CARD_H * cs / math.max(1, vp.Y), 0, 0.6)
				cf *= CFrame.Angles(-math.rad(fov * frac / 3), 0, 0)
			end
			c.CFrame = cf
			c.Focus = CFrame.new(look)
			local s = 0.5 + 0.5 * math.sin(t * 3)
			local b = beam
			if b then
				b.Transparency = 0.62 + 0.15 * s
			end
			local g = tag
			if g then
				g.StudsOffset = Vector3.new(0, 6 * s, 0)
			end
			if not Motion.reduced() then
				placeRing(dashes, sel.o, t * 0.25)
			end
		end)

		-- The card along the foot of the screen.
		local holder = Ui.new("Frame", { Name = "CardHolder", AnchorPoint = if side then Vector2.new(1, 1) else Vector2.new(0.5, 1), Position = if side then UDim2.new(1, -foot, 1, -foot) else UDim2.new(0.5, 0, 1, -foot), Size = UDim2.fromOffset(CARD_W, CARD_H), BackgroundTransparency = 1, ZIndex = 4, Parent = gui })
		Ui.new("UIScale", { Scale = cs, Parent = holder })
		local BASE = 8
		Ui.new("Frame", { Name = "CardDrop", Position = UDim2.fromOffset(6, BASE + 8), Size = UDim2.new(1, 0, 1, -BASE), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.65, BorderSizePixel = 0, ZIndex = 0, Parent = holder }, { Ui.corner(24) })
		Ui.new("Frame", { Name = "CardBase", Position = UDim2.fromOffset(0, BASE), Size = UDim2.new(1, 0, 1, -BASE), BackgroundColor3 = Color3.fromHex("#22365e"), BorderSizePixel = 0, ZIndex = 1, Parent = holder }, { Ui.corner(24), Ui.stroke(3, Ui.LINE) })
		local card = Ui.new("Frame", { Name = "Card", Size = UDim2.new(1, 0, 1, -BASE), BackgroundColor3 = Ui.SHEET, BorderSizePixel = 0, ZIndex = 2, Parent = holder }, { Ui.corner(24), Ui.stroke(3, Ui.LINE), Ui.gradient("#ffffff", "#dbe7f7") })
		local HEAD = 52
		local banner = Ui.new("Frame", { Name = "Banner", Size = UDim2.new(1, 0, 0, HEAD), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = card }, { Ui.corner(22), Ui.gradient("#6cb6ff", "#2263d6") })
		Ui.new("Frame", { Name = "Square", Position = UDim2.new(0, 0, 1, -22), Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = banner }, { Ui.gradient("#3d86e6", "#2263d6") })
		Ui.new("Frame", { Name = "Rule", Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = Ui.LINE, BorderSizePixel = 0, ZIndex = 2, Parent = banner })
		Ui.new("Frame", { Name = "Gloss", Position = UDim2.fromOffset(18, 5), Size = UDim2.new(1, -36, 0, 5), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 2, Parent = banner }, { Ui.round() })
		Ui.text({ Text = "Pick your spot!", TextSize = 28, Stroke = 2.5, StrokeColor = Ui.LINE, Shadow = 3, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, HEAD - 6), ZIndex = 3, Parent = banner })

		-- What's picked: one bold title, centred (Kegan: no small grey lines under it). While the
		-- town builds, the title counts it in.
		local headline
		local isBest = sel ~= nil and best ~= nil and sel.i == best.i
		if sel then
			headline = if isBest then "Best spot" else plotName(sel.i)
		else
			headline = "Every plot is taken"
		end
		-- Title and BEST tag are centred together; the title stays full width so the build
		-- progress fits in its place.
		local TAG_W = 46
		local shift = if isBest then math.floor((8 + TAG_W) / 2) else 0
		local head = Ui.text({ Text = headline, TextSize = 26, TextColor3 = Ui.INK, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(18 - shift, HEAD + 12), Size = UDim2.new(1, -36, 0, 30), Parent = card })
		if isBest then
			local w = Ui.textWidth(headline, 26)
			local badge = Ui.new("Frame", { Name = "BestTag", Position = UDim2.fromOffset(math.floor(CARD_W / 2 - shift + w / 2 + 8), HEAD + 18), Size = UDim2.fromOffset(TAG_W, 20), BackgroundColor3 = Color3.fromHex("#c98a00"), BorderSizePixel = 0, Parent = card }, { Ui.corner(999), Ui.stroke(1.5, Color3.fromHex("#5c3d00")) })
			local f = Ui.new("Frame", { Name = "Face", Position = UDim2.fromOffset(0, -2), Size = UDim2.fromScale(1, 1), BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 2, Parent = badge }, { Ui.corner(999), Ui.stroke(1.5, Color3.fromHex("#5c3d00")), Ui.gradient("#fff09a", "#ffb800") })
			Ui.text({ Text = "BEST", TextSize = 14, TextColor3 = Color3.fromHex("#5c3d00"), Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = f })
		end
		note = head
		NOTE = headline

		-- Browse: ◀ and ▶ either side of the big button.
		local BTN_Y = HEAD + 56
		local function go(step: number)
			if #free < 2 then
				return
			end
			local n = (at - 1 + step) % #free + 1
			picked = free[n].i
			draw()
		end
		local function arrow(name: string, x: UDim, anchorX: number, flip: boolean, step: number)
			local s, f = Ui.button({ Name = name, AnchorPoint = Vector2.new(anchorX, 0), Position = UDim2.new(x.Scale, x.Offset, 0, BTN_Y + 4), Size = UDim2.fromOffset(54, 58), Parent = card }, if #free > 1 then "garage" else "grey", function()
				go(step)
			end, { radius = 16, stroke = 3, drop = 5, dark = 1, strokeColor = Ui.LINE })
			local icon = Icons.draw("back", f, 26, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
			if flip then
				icon.Rotation = 180
			end
			return s
		end
		arrow("Prev", UDim.new(0, 20), 0, false, -1)
		arrow("Next", UDim.new(1, -20), 1, true, 1)
		local bShadow = Ui.button({ Name = "Build", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, BTN_Y + 4), Size = UDim2.new(1, -2 * (20 + 54 + 16), 0, 58), Parent = card }, if sel then "green" else "grey", function()
			if sel then
				claimPicked(sel.i)
			end
		end, {
			radius = 16,
			stroke = 3,
			drop = 5,
			dark = 1,
			strokeColor = Color3.fromHex(if sel then "#0f3d14" else "#78909c"),
			text = "Build here!",
			textSize = 25,
			textColor = if sel then Ui.WHITE else Color3.fromHex("#546e7a"),
			textShadow = if sel then 2.5 else nil,
			textStroke = if sel then 2 else nil,
			textStrokeColor = Color3.fromHex("#0f3d14"),
		})
		local _b = bShadow
		-- The flat map, for the whole picture.
		local mShadow, mFace = Ui.button({ Name = "MapButton", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, BTN_Y + 4 + 58 + 22), Size = UDim2.fromOffset(160, 36), Parent = card }, "white", function()
			mode = "map"
			draw()
		end, { radius = 17, stroke = 2, drop = 4, dark = 1, flat = true, strokeColor = Color3.fromHex("#8aa3c7"), text = "See the map", textSize = 16, textColor = Ui.BLUE })
		local _m = mShadow
		mFace.Name = "Map"
		Motion.pop(holder, 0.3, 0.85)
	end

	-- ── The plot map on the world map's own art (Art = shared/PlotMapArt) ─────────────────────
	-- World (x, z) -> share of the picture across and down: turned as shared/Places.mapXY is
	-- (Meridian to the right), centred on the hub, Art.ext studs each way.
	local R2 = math.sqrt(0.5)
	local function artAt(x: number, z: number): (number, number)
		local a = -R2 * x - R2 * z
		local u = -R2 * x + R2 * z
		return 0.5 + a / Art.ext, 0.5 - u / Art.ext
	end
	-- The picture's own rim (past the world's edge it is see-through) is cut off this much each side.
	local CROP = 0.043
	local INK_DARK = Color3.fromHex("#14223f")
	local GREEN_INK = Color3.fromHex("#2e5a1c")
	-- The Hub's venues that a plot can be next to (shared/TownSquare.SPARE cells that are built), by
	-- grid cell: what the card's chips show.
	local VENUES = {
		["0,0"] = { name = "Hub", icon = "star", top = "#5ea8ff", bottom = "#2b6be0" },
		["1,-1"] = { name = "Dragway", icon = "flag", top = "#ff9a5c", bottom = "#f0592a" },
		["-1,1"] = { name = "Hub Circuit", icon = "trophy", top = "#ff6f6f", bottom = "#d63a3a" },
	}

	local function drawPictureMap(gui: ScreenGui, lots: { any }, sel: any, best: any, pitch: number, mapAt: Vector2, side: number, cardAt: Vector2, cs: number, wide: boolean)
		-- On a wide screen the map takes the whole height (the HUD is hidden while picking, client/
		-- Picking; only Roblox's own buttons sit along the top), the card beside it.
		if wide then
			local cam = workspace.CurrentCamera
			local view = gui.AbsoluteSize
			if (view.X < 2 or view.Y < 2) and cam then
				view = cam.ViewportSize
			end
			local top = math.max(56, view.Y * 0.07)
			local foot = math.max(14, view.Y * 0.03)
			local gap = math.max(14, view.X * 0.02)
			cs = math.clamp(math.min((view.Y - top - foot) / 300, view.X * 0.32 / 340), 0.5, 1)
			side = math.max(120, math.min(view.Y - top - foot, view.X - 340 * cs - gap * 3))
			local x0 = (view.X - (side + gap + 340 * cs)) / 2
			mapAt = Vector2.new(x0, top + (view.Y - top - foot - side) / 2)
			cardAt = Vector2.new(x0 + side + gap, 0)
		end
		-- Behind it a deep, soft green (the bright sky-and-field ground was for the drawn board).
		local ground = gui:FindFirstChild("Ground")
		if ground and ground:IsA("Frame") then
			ground.BackgroundColor3 = Ui.WHITE
			local g = ground:FindFirstChildOfClass("UIGradient")
			if g then
				g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex("#3f6b3c")), ColorSequenceKeypoint.new(1, Color3.fromHex("#1a3320")) })
			end
		end
		-- The map: a rounded window onto the picture, a soft shadow and a white rim.
		Ui.new("Frame", { Name = "Drop", Position = UDim2.fromOffset(mapAt.X + 4, mapAt.Y + 12), Size = UDim2.fromOffset(side, side), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.62, BorderSizePixel = 0, ZIndex = 1, Parent = gui }, { Ui.corner(30) })
		local board = Ui.new("Frame", {
			Name = "Board",
			Position = UDim2.fromOffset(mapAt.X, mapAt.Y),
			Size = UDim2.fromOffset(side, side),
			BackgroundColor3 = Color3.fromHex("#a8d88a"),
			BorderSizePixel = 0,
			ClipsDescendants = true,
			ZIndex = 3,
			Parent = gui,
		}, { Ui.corner(28), Ui.stroke(4, Ui.WHITE, 0.1) })
		local img = side / (1 - 2 * CROP)
		local k = img / 2040 -- sizes below are in the picture's drawn pixels (2040 across)
		local function picture(name: string, key: string, id: number, parent: Instance, props: { [string]: any }): ImageLabel
			local p = Ui.new("ImageLabel", { Name = name, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Stretch, Parent = parent })
			for k2, v in props do
				(p :: any)[k2] = v
			end
			p:SetAttribute("Key", key) -- (previews find the picture by it)
			pcall(Pictures.set, p, "Image", id)
			return p
		end
		picture("Art", "worldmap:plots", Art.id, board, { Position = UDim2.fromOffset(-CROP * img, -CROP * img), Size = UDim2.fromOffset(img, img), ZIndex = 3 })
		local function pos(x: number, z: number, dy: number?): UDim2
			local fx, fy = artAt(x, z)
			return UDim2.fromOffset((fx - CROP) * img, (fy - CROP) * img + (dy or 0) * k)
		end
		local function size(n: number, least: number): number
			return math.max(least, math.floor(n * k + 0.5))
		end
		-- A word on the map in the title font, white with a thick dark outline (Roblox's world labels).
		local function label(text: string, at: UDim2, ts: number, color: Color3?, ink: Color3?, z: number?, most: number?): TextLabel
			local w = Ui.textWidth(text, ts) + 16
			if most then
				w = math.min(w, most)
			end
			return Ui.text({ Text = text, TextSize = ts, TextColor3 = color or Ui.WHITE, Stroke = math.max(1.5, ts * 0.11), StrokeColor = ink or INK_DARK, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(w, ts + 8), ZIndex = z or 8, Parent = board })
		end
		local plotHalf = pitch * 0.31 * math.sqrt(2) / Art.ext * img -- a plot's lawn, corner to middle, on screen
		local townSide = Art.townSize * img
		for _, l in lots do
			local x, z = l.o.X, l.o.Z
			local isSel = sel ~= nil and l.i == sel.i
			if not l.free then
				picture(`Town{l.i}`, "worldmap:town", Art.town, board, { AnchorPoint = Vector2.new(0.5, 0.5), Position = pos(x, z), Size = UDim2.fromOffset(townSide, townSide), ZIndex = 4 })
				local face = size(70, 22)
				local head = Ui.new("Frame", { Name = `Owner{l.i}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos(x, z, -8), Size = UDim2.fromOffset(face, face), BackgroundColor3 = Color3.fromHex("#bfe0ff"), BorderSizePixel = 0, ZIndex = 6, Parent = board }, { Ui.corner(999), Ui.stroke(math.max(2, face * 0.06), Ui.WHITE), Ui.gradient("#cfe7ff", "#8cc4f5") })
				if l.owner and l.owner > 0 then
					Ui.new("ImageLabel", { Name = "Face", Image = `rbxthumb://type=AvatarHeadShot&id={l.owner}&w=150&h=150`, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = head }, { Ui.corner(999) })
				end
				local name = if friends[l.owner or 0] then `💛 {l.name}` else l.name
				label(name, pos(x, z, 62), size(30, 11), nil, nil, 7, plotHalf * 1.5)
			else
				if isSel then
					-- The picked lawn glows gold and breathes; a gold pin bobs over it.
					local d = plotHalf * math.sqrt(2) -- the lawn's side
					local glow = Ui.new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = pos(x, z), Size = UDim2.fromOffset(d * 1.06, d * 1.06), Rotation = 45, BackgroundColor3 = Color3.fromHex("#ffe680"), BackgroundTransparency = 0.72, BorderSizePixel = 0, ZIndex = 4, Parent = board }, { Ui.corner(math.floor(d * 0.16)) })
					local rim = Ui.stroke(math.max(3, 5 * k * 2), C.gold)
					rim.Parent = glow
					local halo = Ui.new("Frame", { Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 14, 1, 14), BackgroundTransparency = 1, ZIndex = 4, Parent = glow }, { Ui.corner(math.floor(d * 0.2)), Ui.stroke(math.max(4, 10 * k * 2), C.gold, 0.6) })
					local haloStroke = halo:FindFirstChildOfClass("UIStroke")
					label(tostring(plotNo[l.i] or l.i + 1), pos(x, z, 4), size(46, 13), Color3.fromHex("#fff6c8"), GREEN_INK, 6)
					local pinS = size(60, 20)
					local pin = Ui.new("Frame", { Name = "Pin", AnchorPoint = Vector2.new(0.5, 1), Position = pos(x, z, -30), Size = UDim2.fromOffset(pinS, pinS * 1.3), BackgroundTransparency = 1, ZIndex = 9, Parent = board })
					-- (A pin: a gold ball with a white middle over a turned square for its point.)
					Ui.new("Frame", { Name = "Point", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromOffset(pinS * 0.6, pinS * 0.6), Rotation = 45, BackgroundColor3 = Color3.fromHex("#ffb400"), BorderSizePixel = 0, ZIndex = 9, Parent = pin }, { Ui.corner(math.floor(pinS * 0.08)), Ui.stroke(math.max(1.5, pinS * 0.05), Color3.fromHex("#7a5200")) })
					Ui.new("Frame", { Name = "Ball", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(pinS, pinS), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 10, Parent = pin }, {
						Ui.corner(999),
						Ui.stroke(math.max(1.5, pinS * 0.05), Color3.fromHex("#7a5200")),
						Ui.gradient("#fff3a6", "#ffb400"),
						Ui.new("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.36, 0.36), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 11 }, { Ui.corner(999) }),
					})
					local home = pin.Position
					Motion.loop(pin, function(t)
						local s = 0.5 + 0.5 * math.sin(t * 3.2)
						if not Motion.reduced() then
							pin.Position = home + UDim2.fromOffset(0, -s * pinS * 0.18)
						end
						glow.BackgroundTransparency = 0.78 - 0.12 * s
						if haloStroke then
							haloStroke.Transparency = 0.45 + 0.4 * (1 - s)
						end
						rim.Color = C.gold:Lerp(Ui.WHITE, 0.4 * s)
					end)
				else
					label(tostring(plotNo[l.i] or l.i + 1), pos(x, z, 4), size(40, 12), nil, GREEN_INK, 5)
				end
				-- Tap a free lawn to pick it (the map stays; the card follows).
				local tap = Ui.new("TextButton", { Name = `Tap{l.i}`, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos(x, z), Size = UDim2.fromOffset(plotHalf * 1.4, plotHalf * 1.4), ZIndex = 12, Parent = board })
				tap.Activated:Connect(function()
					picked = l.i
					draw()
				end)
			end
		end
		-- The places round the plots: the Hub, its two venues, and the way to Meridian.
		local ts = size(40, 12)
		label("Hub", pos(0, 0, 4), ts)
		label("Hub Circuit", pos(-pitch, pitch, -112), ts)
		label("Dragway", pos(pitch, -pitch, -10), ts).Position += UDim2.fromOffset(72 * k, 0)
		do
			-- Off the plain's right-hand corner, down the slope the highway takes.
			local fx, fy = 0.765, 0.784
			local m = label("Meridian City", UDim2.fromOffset((fx - CROP) * img, (fy - CROP) * img), size(34, 11))
			local a = math.floor(m.TextSize * 1.1)
			local arrow = Icons.draw("back", m, a, Ui.WHITE, nil, UDim2.new(1, -4, 0.5, 0), Vector2.new(0, 0.5))
			arrow.Rotation = 180
		end

		-- The card: the fly-over card's look, with what's next door and how many are free.
		local free = {}
		local nFree = 0
		for _, l in lots do
			if l.free then
				table.insert(free, l)
				nFree += 1
			end
		end
		local at = 1
		for n, l in free do
			if sel and l.i == sel.i then
				at = n
			end
		end
		-- What's next door: the Hub's venues, then the neighbours' towns.
		local chips = {}
		if sel then
			local gx, gz = math.round(sel.o.X / pitch), math.round(sel.o.Z / pitch)
			for dx = -1, 1 do
				for dz = -1, 1 do
					local v = VENUES[`{gx + dx},{gz + dz}`]
					if v and #chips < 2 and (dx ~= 0 or dz ~= 0) then
						table.insert(chips, { venue = v })
					end
				end
			end
			for _, l in lots do
				if #chips < 2 and not l.free and l.owner then
					local ox, oz = math.round(l.o.X / pitch), math.round(l.o.Z / pitch)
					if math.max(math.abs(ox - gx), math.abs(oz - gz)) == 1 then
						table.insert(chips, { owner = l })
					end
				end
			end
		end
		local HEAD = 60
		local ROW_Y = HEAD + 16
		local CHIP_Y = ROW_Y + 50
		local BTN_Y = if #chips > 0 then CHIP_Y + 46 + 18 else ROW_Y + 54
		local H = BTN_Y + 64 + 22
		local W = 340
		-- Anchored at its middle, so its UIScale (and Motion.pop's) shrink it round that point.
		local cy = if wide then mapAt.Y + side / 2 else cardAt.Y + H * cs / 2
		local holder = Ui.new("Frame", { Name = "CardHolder", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cardAt.X + W * cs / 2, cy), Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, ZIndex = 4, Parent = gui })
		Ui.new("UIScale", { Scale = cs, Parent = holder })
		local BASE = 8
		Ui.new("Frame", { Name = "CardDrop", Position = UDim2.fromOffset(4, BASE + 10), Size = UDim2.new(1, 0, 1, -BASE), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.62, BorderSizePixel = 0, ZIndex = 0, Parent = holder }, { Ui.corner(26) })
		Ui.new("Frame", { Name = "CardBase", Position = UDim2.fromOffset(0, BASE), Size = UDim2.new(1, 0, 1, -BASE), BackgroundColor3 = Color3.fromHex("#1e3566"), BorderSizePixel = 0, ZIndex = 1, Parent = holder }, { Ui.corner(26) })
		local card = Ui.new("Frame", { Name = "Card", Size = UDim2.new(1, 0, 1, -BASE), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 2, Parent = holder }, { Ui.corner(26), Ui.gradient("#ffffff", "#e3ecf8") })
		local banner = Ui.new("Frame", { Name = "Banner", Size = UDim2.new(1, 0, 0, HEAD), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 2, Parent = card }, { Ui.gradient("#6cb6ff", "#2263d6") })
		Ui.new("Frame", { Name = "Gloss", Position = UDim2.fromOffset(20, 6), Size = UDim2.new(1, -40, 0, 6), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 3, Parent = banner }, { Ui.round() })
		Ui.text({ Text = "Pick your spot!", TextSize = 29, Stroke = 2.5, StrokeColor = INK_DARK, Shadow = 3, Position = UDim2.fromOffset(0, 5), Size = UDim2.new(1, 0, 0, HEAD - 8), ZIndex = 4, Parent = banner })

		-- Plot N (and BEST), and how many are free on the right.
		local isBest = sel ~= nil and best ~= nil and sel.i == best.i
		local headline = if sel then plotName(sel.i) else "Every plot is taken"
		local head = Ui.text({ Text = headline, TextSize = 32, TextColor3 = INK_DARK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(18, ROW_Y), Size = UDim2.new(1, -36, 0, 40), ZIndex = 3, Parent = card })
		if isBest then
			local w = Ui.textWidth(headline, 32)
			local badge = Ui.new("Frame", { Name = "BestTag", Position = UDim2.fromOffset(18 + w + 10, ROW_Y + 9), Size = UDim2.fromOffset(58, 26), BackgroundColor3 = Color3.fromHex("#b07a00"), BorderSizePixel = 0, ZIndex = 3, Parent = card }, { Ui.corner(999) })
			local f = Ui.new("Frame", { Name = "Face", Position = UDim2.fromOffset(0, -3), Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 4, Parent = badge }, { Ui.corner(999), Ui.gradient("#fff09a", "#ffb800") })
			Ui.text({ Text = "BEST", TextSize = 16, TextColor3 = Color3.fromHex("#5c3d00"), Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = f })
		end
		do
			local text = `{nFree} free`
			local tw = Ui.textWidth(text, 18)
			local box = Ui.new("Frame", { Name = "Free", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, ROW_Y + 8), Size = UDim2.fromOffset(tw + 26, 26), BackgroundTransparency = 1, ZIndex = 3, Parent = card })
			Ui.new("Frame", { Name = "Lawn", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(8, 13), Size = UDim2.fromOffset(12, 12), Rotation = 45, BackgroundColor3 = Color3.fromHex("#b4de96"), BorderSizePixel = 0, ZIndex = 3, Parent = box }, { Ui.corner(3), Ui.stroke(2, Color3.fromHex("#2a8a2f")) })
			Ui.text({ Text = text, TextSize = 18, TextColor3 = Color3.fromHex("#2a8a2f"), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, tw + 4, 1, 0), ZIndex = 3, Parent = box })
			-- (The count steps aside for the title when the BEST tag needs the room.)
			if isBest and 18 + Ui.textWidth(headline, 32) + 10 + 58 + 10 > W - 18 - tw - 26 then
				box:Destroy()
			end
		end
		note = head
		NOTE = headline

		-- Next door: white chips, each a coloured icon tile and a name.
		if #chips > 0 then
			local cw = if #chips == 1 then W - 36 else (W - 36 - 10) / 2
			for n, c in chips do
				local chip = Ui.new("Frame", { Name = "NextDoor", Position = UDim2.fromOffset(18 + (n - 1) * (cw + 10), CHIP_Y), Size = UDim2.fromOffset(cw, 46), BackgroundColor3 = Color3.fromHex("#b9c9e0"), BorderSizePixel = 0, ZIndex = 3, Parent = card }, { Ui.corner(14) })
				local face = Ui.new("Frame", { Name = "Face", Position = UDim2.fromOffset(0, -3), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 4, Parent = chip }, { Ui.corner(14) })
				local tile = Ui.new("Frame", { Name = "Tile", Position = UDim2.fromOffset(7, 7), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 5, Parent = face }, { Ui.corner(10) })
				local name
				if c.venue then
					Ui.gradient(c.venue.top, c.venue.bottom).Parent = tile
					if c.venue.icon == "star" then
						local pic = Icons.picture("star", tile, 22) :: GuiObject
						pic.AnchorPoint = Vector2.new(0.5, 0.5)
						pic.Position = UDim2.fromScale(0.5, 0.5)
						pic.ZIndex = 6
					else
						Icons.draw(c.venue.icon, tile, 22, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
					end
					name = c.venue.name
				else
					tile.BackgroundColor3 = Color3.fromHex("#d8e6f5")
					Ui.corner(999).Parent = tile
					Ui.new("ImageLabel", { Name = "Face", Image = `rbxthumb://type=AvatarHeadShot&id={c.owner.owner}&w=48&h=48`, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = tile }, { Ui.corner(999) })
					name = c.owner.name
				end
				local ts = 16
				while ts > 11 and Ui.textWidth(name, ts) > cw - 54 do
					ts -= 1
				end
				Ui.text({ Text = name, TextSize = ts, TextColor3 = INK_DARK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -52, 1, 0), ZIndex = 5, Parent = face })
			end
		end

		-- ◀ BUILD HERE! ▶
		local function go(step: number)
			if #free < 2 then
				return
			end
			picked = free[(at - 1 + step) % #free + 1].i
			draw()
		end
		local function arrow(name: string, x: UDim, anchorX: number, flip: boolean, step: number)
			local _, f = Ui.button({ Name = name, AnchorPoint = Vector2.new(anchorX, 0), Position = UDim2.new(x.Scale, x.Offset, 0, BTN_Y), Size = UDim2.fromOffset(56, 62), Parent = card }, if #free > 1 then "garage" else "grey", function()
				go(step)
			end, { radius = 16, stroke = 3, drop = 5, dark = 1, strokeColor = Ui.LINE })
			local icon = Icons.draw("back", f, 26, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
			if flip then
				icon.Rotation = 180
			end
		end
		arrow("Prev", UDim.new(0, 18), 0, false, -1)
		arrow("Next", UDim.new(1, -18), 1, true, 1)
		Ui.button({ Name = "Build", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, BTN_Y), Size = UDim2.new(1, -2 * (18 + 56 + 12), 0, 62), Parent = card }, if sel then "green" else "grey", function()
			if sel then
				claimPicked(sel.i)
			end
		end, {
			radius = 16,
			stroke = 3,
			drop = 5,
			dark = 1,
			strokeColor = Color3.fromHex(if sel then "#0f3d14" else "#78909c"),
			text = "Build here!",
			textSize = 26,
			textColor = if sel then Ui.WHITE else Color3.fromHex("#546e7a"),
			textShadow = if sel then 2.5 else nil,
			textStroke = if sel then 2 else nil,
			textStrokeColor = Color3.fromHex("#0f3d14"),
		})
		Motion.pop(holder, 0.3, 0.85)
		threeD(false)
	end

	draw = function()
		clear()
		Picking.set(true)
		local world = workspace:FindFirstChild("World")
		local plots = world and world:FindFirstChild("Plots")
		if not plots then
			return
		end
		local pitch = (world :: Instance):GetAttribute("Pitch")
		local rings = (world :: Instance):GetAttribute("Rings")
		if type(pitch) ~= "number" or type(rings) ~= "number" then
			pitch, rings = 1400, 2
		end
		local span = (2 * rings + 1) * pitch

		-- What's on each plot, and which is best to start with: free next to a friend's town,
		-- else the free one nearest the hub (the server hands them out in that order).
		type Lot = { i: number, o: Vector3, free: boolean, owner: number?, name: string }
		local lots: { Lot } = {}
		for _, m in plots:GetChildren() do
			local i = m:GetAttribute("Index")
			local origin = m:GetAttribute("Origin")
			if type(i) == "number" and typeof(origin) == "Vector3" then
				local owner = m:GetAttribute("Owner")
				table.insert(lots, {
					i = i,
					o = origin :: Vector3,
					free = m:GetAttribute("Free") == true,
					owner = if type(owner) == "number" then owner else nil,
					name = tostring(m:GetAttribute("OwnerName") or "A neighbour"),
				})
			end
		end
		table.sort(lots, function(a, b)
			return a.i < b.i
		end)
		local function friendNear(l: Lot): Lot?
			for _, o in lots do
				if not o.free and o.owner and friends[o.owner] and (o.o - l.o).Magnitude < pitch * 1.5 then
					return o
				end
			end
			return nil
		end
		local best: Lot? = nil
		for _, l in lots do
			if l.free and friendNear(l) then
				best = l
				break
			end
		end
		if not best then
			for _, l in lots do
				if l.free then
					best = l
					break
				end
			end
		end
		local function lotOf(i: number?): Lot?
			for _, l in lots do
				if l.i == i then
					return l
				end
			end
			return nil
		end
		number(lots)
		local sel = lotOf(picked)
		if not sel or not sel.free then
			sel = best
			picked = if best then best.i else nil
		end
		-- Friends' towns are looked up once (it waits on Roblox), then the map is drawn again.
		if not friendsAsked then
			friendsAsked = true
			task.spawn(function()
				local any = false
				for _, l in lots do
					if l.owner and l.owner ~= me.UserId then
						local ok, yes = pcall(function()
							return me:IsFriendsWith(l.owner :: number)
						end)
						if ok and yes then
							friends[l.owner :: number] = true
							any = true
						end
					end
				end
				if any and #shown > 0 and me:GetAttribute("NeedsPlot") == true then
					picked = nil
					draw()
				end
			end)
		end

		if mode == "fly" then
			drawFly(lots, best, sel, friendNear, pitch)
			return
		end
		TownCamera.setPaused(false)
		TownCamera.setOverview(true)

		local hudGui = ctx.gui :: any
		local gui = Ui.new("ScreenGui", {
			Name = "PlotMap",
			IgnoreGuiInset = true,
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = (if hudGui and hudGui:IsA("ScreenGui") then hudGui.DisplayOrder else 0) - 1,
			Parent = me:WaitForChild("PlayerGui"),
		}) :: ScreenGui
		table.insert(shown, gui)
		Ui.new("Frame", { Name = "Ground", ZIndex = 0, BorderSizePixel = 0, BackgroundColor3 = C.field, Size = UDim2.fromScale(1, 1), Parent = gui }, {
			Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C.sky), ColorSequenceKeypoint.new(0.18, Color3.fromHex("#c9e7a0")), ColorSequenceKeypoint.new(0.32, C.field), ColorSequenceKeypoint.new(1, Color3.fromHex("#7f9a3b")) }) }),
		})

		-- Layout: the map and a card beside it (wide screens) or under it (tall ones), between
		-- the HUD along the top and the screen's foot. The HUD is drawn at 1280x800 and shrunk to
		-- fit, as Hud does, to no less than 0.55. The card is the one thing to read here, so on a
		-- phone it keeps as much of its full size as the screen has room for (cs), not the HUD's.
		-- The screen the GUI is drawn on (the camera's view can be bigger than it, which pushed
		-- the board's bottom row off the screen on a computer).
		local cam = workspace.CurrentCamera
		local view = gui.AbsoluteSize
		if (view.X < 2 or view.Y < 2) and cam then
			view = cam.ViewportSize
		end
		local hs = math.clamp(math.min(view.X / 1280, view.Y / 800), 0.55, 1)
		-- Clear of the HUD's top middle (town name, MY CARS, the goal tracker end near 110).
		local top, foot = 118 * hs, 12 * hs
		local CARD_W, CARD_H = 340, 338
		local wide = view.X >= view.Y * 1.15
		local side, mapAt, cardAt
		local cs
		if wide then
			cs = math.clamp(math.min((view.Y - top - foot) * 0.94 / (CARD_H + 8), view.X * 0.42 / CARD_W), math.min(hs, 0.55), 1)
			side = math.max(120, math.min(view.Y - top - foot - 26 * hs, view.X - (CARD_W + 60) * cs))
			local total = side + 24 * hs + CARD_W * cs
			local x0 = (view.X - total) / 2
			mapAt = Vector2.new(x0, top + (view.Y - top - foot - side - 20 * hs) / 2)
			local cy = mapAt.Y + (side - CARD_H * cs) / 2
			cardAt = Vector2.new(x0 + side + 24 * hs, math.clamp(cy, top, math.max(top, view.Y - foot - CARD_H * cs)))
		else
			cs = math.clamp((view.X - 24) / CARD_W, hs, 1)
			side = math.max(120, math.min(view.X - 24, view.Y - top - foot - (CARD_H + 16) * cs - 26 * hs))
			mapAt = Vector2.new((view.X - side) / 2, top)
			cardAt = Vector2.new((view.X - CARD_W * cs) / 2, top + side + 30 * hs)
		end

		-- The world map's own art (shared/PlotMapArt, tools/worldmap --plots; Kegan picked it
		-- 2026-12-21 over a drawn toy board): the plain and the land round it, turned as the M map is
		-- (Meridian to the right), every plot an empty lawn. Over it: taken plots get a town picture,
		-- the owner's face and name; free ones their number; the picked one a gold glow and a pin;
		-- the Hub, its corner venues and the way to Meridian their names in the title font.
		if Art and Art.id ~= 0 and Art.town ~= 0 then
			drawPictureMap(gui, lots, sel, best, pitch, mapAt, side, cardAt, cs, wide)
			return
		end

		-- The board: a chunky slab of turf standing on the ground (a darker side below its top,
		-- a soft drop under that), so the whole map reads as a toy board, not a flat drawing.
		local thick = math.max(6, math.floor(side * 0.026))
		local RIM = Color3.fromHex("#2f4410")
		Ui.new("Frame", { Name = "Drop", Position = UDim2.fromOffset(mapAt.X + 8, mapAt.Y + thick + 12), Size = UDim2.fromOffset(side, side), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 1, Parent = gui }, { Ui.corner(22) })
		Ui.new("Frame", { Name = "BoardSide", Position = UDim2.fromOffset(mapAt.X, mapAt.Y + thick), Size = UDim2.fromOffset(side, side), BackgroundColor3 = C.edge, BorderSizePixel = 0, ZIndex = 2, Parent = gui }, {
			Ui.corner(22),
			Ui.stroke(3, RIM),
			Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 150, 150)) }) }),
		})
		local board = Ui.new("Frame", {
			Name = "Board",
			Position = UDim2.fromOffset(mapAt.X, mapAt.Y),
			Size = UDim2.fromOffset(side, side),
			BackgroundColor3 = C.board,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			ZIndex = 3,
			Parent = gui,
		}, {
			Ui.corner(22),
			Ui.stroke(3, RIM),
			-- Lit from above: the far edge a touch brighter than the near one.
			Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 214, 214)) }) }),
		})
		local k = side / span
		local function at(x: number, z: number): UDim2
			return UDim2.fromOffset((x + span / 2) * k, (z + span / 2) * k)
		end
		local function rect(parent: Instance, name: string, x: number, z: number, sx: number, sz: number, color: Color3, zi: number?): Frame
			return Ui.new("Frame", {
				Name = name,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = at(x, z),
				Size = UDim2.fromOffset(math.max(2, sx * k), math.max(2, sz * k)),
				BorderSizePixel = 0,
				BackgroundColor3 = color,
				ZIndex = zi or 1,
				Parent = parent,
			})
		end
		local function darker(c: Color3, by: number): Color3
			return c:Lerp(Color3.new(0, 0, 0), by)
		end
		local function lighter(c: Color3, by: number): Color3
			return c:Lerp(Color3.new(1, 1, 1), by)
		end
		local SHADE = Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, Color3.fromRGB(222, 222, 222)) }) })
		-- Trees in the corners between the roads (always the same ones): round crowns with a lit
		-- top and a shadow on the grass.
		local rng = Random.new(7)
		local cell = pitch
		for gx = -rings, rings do
			for gz = -rings, rings do
				for _ = 1, 2 do
					local cx = gx * cell + (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(0.33, 0.43) * cell
					local cz = gz * cell + (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(0.33, 0.43) * cell
					local r = rng:NextNumber(100, 160)
					local col = Color3.fromHex(TREES[rng:NextInteger(1, #TREES)])
					local sh = rect(board, "TreeShadow", cx + r * 0.18, cz + r * 0.42, r * 1.05, r * 0.5, Color3.new(0, 0, 0), 1)
					sh.BackgroundTransparency = 0.72
					Ui.corner(999).Parent = sh
					local t = rect(board, "Tree", cx, cz, r, r, darker(col, 0.08), 2)
					Ui.corner(999).Parent = t
					Ui.stroke(1.5, darker(col, 0.45), 0.2).Parent = t
					Ui.new("Frame", { Name = "Lit", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.42, 0.38), Size = UDim2.fromScale(0.55, 0.55), BorderSizePixel = 0, BackgroundColor3 = lighter(col, 0.3), ZIndex = 2, Parent = t }, { Ui.corner(999) })
				end
			end
		end
		-- Roads sunk into the turf, with a dashed middle line.
		local roadW = math.max(5, 44 * k * 3) / k
		for r = -rings, rings + 1 do
			local line = (r - 0.5) * pitch
			rect(board, "RoadX", 0, line, span, roadW, C.road, 3)
			rect(board, "RoadZ", line, 0, roadW, span, C.road, 3)
		end
		local dash = math.max(1, roadW * k * 0.16) / k
		for r = -rings, rings + 1 do
			local line = (r - 0.5) * pitch
			local n = -span / 2 + pitch * 0.25
			while n < span / 2 do
				rect(board, "Dash", n, line, pitch * 0.18, dash, C.dash, 4)
				rect(board, "Dash", line, n, dash, pitch * 0.18, C.dash, 4)
				n += pitch * 0.33
			end
		end
		-- The hub: a raised round plaza with a pond in the middle.
		local hubLift = math.max(2, math.floor(420 * k * 0.06))
		local hubSide = rect(board, "HubSide", 0, 0, 420, 420, darker(C.plaza, 0.25), 5)
		hubSide.Position += UDim2.fromOffset(0, hubLift)
		Ui.corner(999).Parent = hubSide
		local plaza = rect(board, "Hub", 0, 0, 420, 420, C.plaza, 6)
		Ui.corner(999).Parent = plaza
		Ui.stroke(2, darker(C.plaza, 0.45), 0.2).Parent = plaza
		local pond = rect(plaza, "Pond", 0, 0, 0, 0, C.water, 6)
		pond.Position = UDim2.fromScale(0.5, 0.5)
		pond.Size = UDim2.fromScale(0.44, 0.44)
		Ui.corner(999).Parent = pond
		Ui.stroke(2, darker(C.water, 0.35), 0.1).Parent = pond
		Ui.new("Frame", { Name = "Glint", Position = UDim2.fromScale(0.22, 0.2), Size = UDim2.fromScale(0.3, 0.16), BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.35, ZIndex = 7, Parent = pond }, { Ui.corner(999) })
		local small = side < 330

		-- Each plot is a raised block of turf (its side shows below its top); the picked one stands
		-- taller, with a gold rim and a glow under it.
		local selRing: Frame? = nil
		local selGlow: Frame? = nil
		local px = 1020 * k
		local lift = math.max(3, math.floor(px * 0.055))
		for _, l in lots do
			local free = l.free
			local isSel = sel ~= nil and l.i == sel.i
			local up = if isSel then lift * 2 else 0
			local top = if free then C.lawn else C.taken
			if isSel then
				local glow = rect(board, "Glow", l.o.X, l.o.Z, 1020, 1020, C.gold, 4)
				glow.Size += UDim2.fromOffset(16, 16 + lift)
				glow.Position += UDim2.fromOffset(0, lift / 2)
				glow.BackgroundTransparency = 0.45
				Ui.corner(16).Parent = glow
				selGlow = glow
			end
			local sideFrame = rect(board, `PlotSide{l.i}`, l.o.X, l.o.Z, 1020, 1020, darker(top, 0.32), 5)
			sideFrame.Position += UDim2.fromOffset(0, lift - up)
			sideFrame.Size += UDim2.fromOffset(0, up)
			Ui.corner(10).Parent = sideFrame
			Ui.stroke(2, darker(top, 0.55), 0.1).Parent = sideFrame
			local lot = rect(board, `Plot{l.i}`, l.o.X, l.o.Z, 1020, 1020, top, 6)
			lot.Position += UDim2.fromOffset(0, -up)
			Ui.corner(10).Parent = lot
			Ui.stroke(2, darker(top, 0.5), 0.1).Parent = lot
			SHADE:Clone().Parent = lot
			if free then
				-- A "for sale" sign on a post: a white board with a grey edge under it, and its
				-- shadow on the grass.
				local sw, sh = math.max(14, px * 0.48), math.max(8, px * 0.21)
				local edge = math.max(2, math.floor(sh * 0.14))
				Ui.new("Frame", { Name = "SignShadow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, sw * 0.08, 0.68, 0), Size = UDim2.fromOffset(sw * 0.8, math.max(3, sh * 0.35)), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.78, BorderSizePixel = 0, ZIndex = 6, Parent = lot }, { Ui.corner(999) })
				local sign = Ui.new("Frame", { Name = "Sign", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(sw, sh), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 8, Parent = lot }, { Ui.corner(4), Ui.stroke(1.5, Color3.fromHex("#8e2a20")) })
				Ui.new("Frame", { Name = "Edge", Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, edge + 2), BackgroundColor3 = Color3.fromHex("#c9ccd3"), BorderSizePixel = 0, ZIndex = 7, Parent = sign }, { Ui.corner(4), Ui.stroke(1.5, Color3.fromHex("#8e2a20")) })
				Ui.new("Frame", { Name = "Post", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, edge), Size = UDim2.fromOffset(math.max(3, px * 0.05), math.max(4, px * 0.16)), BackgroundColor3 = Color3.fromHex("#8d6e63"), BorderSizePixel = 0, ZIndex = 6, Parent = sign }, { Ui.stroke(1, Color3.fromHex("#4e342e"), 0.2) })
				if sh >= 14 then
					Ui.text({ Text = "FOR SALE", TextSize = math.floor(math.min(sh * 0.6, sw / 5.6)), TextColor3 = Color3.fromHex("#d63a2b"), Size = UDim2.fromScale(1, 1), ZIndex = 9, Parent = sign })
				end
				local tap = Ui.new("TextButton", { Name = "Tap", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 12, Parent = lot })
				tap.Activated:Connect(function()
					-- Fly over to look at it.
					picked = l.i
					mode = "fly"
					draw()
				end)
				if best and l.i == best.i then
					-- A gold "BEST" tag on the plot's corner (a word where there's room, else a dot).
					local bh = math.max(10, math.floor(px * 0.17))
					local bw = if px >= 60 then math.floor(bh * 2.6) else bh
					local badge = Ui.new("Frame", { Name = "Best", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(bw, bh), BackgroundColor3 = Color3.fromHex("#c98a00"), BorderSizePixel = 0, ZIndex = 10, Parent = lot }, { Ui.corner(999), Ui.stroke(1.5, Color3.fromHex("#5c3d00")) })
					local face = Ui.new("Frame", { Name = "Face", Position = UDim2.fromOffset(0, -2), Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 11, Parent = badge }, { Ui.corner(999), Ui.stroke(1.5, Color3.fromHex("#5c3d00")), Ui.gradient("#fff09a", "#ffb800") })
					if px >= 60 then
						Ui.text({ Text = "BEST", TextSize = math.floor(bh * 0.72), TextColor3 = Color3.fromHex("#5c3d00"), Size = UDim2.fromScale(1, 1), ZIndex = 12, Parent = face })
					end
				end
			else
				-- Little houses of the town built there (walls, a roof, a shadow), and its owner.
				local r2 = Random.new(l.i * 31 + 5)
				local spots = { Vector2.new(0.28, 0.3), Vector2.new(0.68, 0.26), Vector2.new(0.36, 0.6), Vector2.new(0.74, 0.56) }
				for _, s in spots do
					local w = px * r2:NextNumber(0.17, 0.22)
					local roof = Color3.fromHex(ROOFS[r2:NextInteger(1, #ROOFS)])
					Ui.new("Frame", { Name = "HouseShadow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(s.X, w * 0.18, s.Y, w * 0.5), Size = UDim2.fromOffset(w * 1.15, w * 0.45), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.75, BorderSizePixel = 0, ZIndex = 6, Parent = lot }, { Ui.corner(999) })
					local wall = Ui.new("Frame", { Name = "House", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(s.X, s.Y), Size = UDim2.fromOffset(w, w * 0.8), BackgroundColor3 = Color3.fromHex("#fff4df"), BorderSizePixel = 0, ZIndex = 7, Parent = lot }, { Ui.corner(2), Ui.stroke(1.5, Color3.fromHex("#6d4c2f"), 0.1) })
					Ui.new("Frame", { Name = "Roof", Position = UDim2.new(-0.12, 0, -0.32, 0), Size = UDim2.new(1.24, 0, 0.62, 0), BackgroundColor3 = roof, BorderSizePixel = 0, ZIndex = 8, Parent = wall }, {
						Ui.corner(3),
						Ui.stroke(1.5, darker(roof, 0.5), 0.1),
						Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.51, Color3.fromRGB(190, 190, 190)), ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 190, 190)) }) }),
					})
					Ui.new("Frame", { Name = "Door", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(0.26, 0.4), BackgroundColor3 = Color3.fromHex("#6d4c2f"), BorderSizePixel = 0, ZIndex = 8, Parent = wall })
				end
				local face = math.max(12, px * 0.28)
				local tag = Ui.new("Frame", { Name = "Owner", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.new(1, -8, 0, face), BackgroundColor3 = Ui.INK, BorderSizePixel = 0, ZIndex = 9, Parent = lot }, { Ui.corner(999), Ui.stroke(2, Ui.WHITE) })
				if l.owner and l.owner > 0 then
					Ui.new("ImageLabel", { Name = "Face", Image = `rbxthumb://type=AvatarHeadShot&id={l.owner}&w=48&h=48`, BackgroundColor3 = Color3.fromHex("#d8e6f5"), Size = UDim2.fromOffset(face, face), ZIndex = 10, Parent = tag }, { Ui.corner(999) })
				end
				Ui.text({ Text = if friends[l.owner or 0] then `💛 {l.name}` else l.name, TextSize = math.floor(math.max(8, math.min(face * 0.6, 16))), TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(face + 4, 0), Size = UDim2.new(1, -face - 10, 1, 0), ZIndex = 10, Parent = tag })
			end
			if isSel then
				local ring = Ui.new("Frame", { Name = "Picked", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 6, 1, 6), BackgroundTransparency = 1, ZIndex = 11, Parent = lot }, { Ui.corner(13), Ui.stroke(if small then 2.5 else 4, C.gold) })
				selRing = ring
			end
		end
		-- The picked plot breathes: its glow pulses and its rim shimmers.
		if selRing then
			local ring = selRing
			local glow = selGlow
			local stroke = ring:FindFirstChildOfClass("UIStroke")
			Motion.loop(ring, function(t)
				local s = 0.5 + 0.5 * math.sin(t * 4)
				if stroke then
					stroke.Color = C.gold:Lerp(Ui.WHITE, 0.55 * s)
				end
				if glow then
					glow.BackgroundTransparency = 0.35 + 0.35 * s
				end
			end)
		end

		-- The card: a chunky sign standing on a navy base, a blue banner across its top with the
		-- welcome on it, what's picked, and one big button.
		local holder = Ui.new("Frame", { Name = "CardHolder", Position = UDim2.fromOffset(cardAt.X, cardAt.Y), Size = UDim2.fromOffset(CARD_W, CARD_H), BackgroundTransparency = 1, ZIndex = 4, Parent = gui })
		Ui.new("UIScale", { Scale = cs, Parent = holder })
		local BASE = 8
		Ui.new("Frame", { Name = "CardDrop", Position = UDim2.fromOffset(6, BASE + 8), Size = UDim2.new(1, 0, 1, -BASE), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.72, BorderSizePixel = 0, ZIndex = 0, Parent = holder }, { Ui.corner(24) })
		Ui.new("Frame", { Name = "CardBase", Position = UDim2.fromOffset(0, BASE), Size = UDim2.new(1, 0, 1, -BASE), BackgroundColor3 = Color3.fromHex("#22365e"), BorderSizePixel = 0, ZIndex = 1, Parent = holder }, { Ui.corner(24), Ui.stroke(3, Ui.LINE) })
		local card = Ui.new("Frame", { Name = "Card", Size = UDim2.new(1, 0, 1, -BASE), BackgroundColor3 = Ui.SHEET, BorderSizePixel = 0, ZIndex = 2, Parent = holder }, { Ui.corner(24), Ui.stroke(3, Ui.LINE), Ui.gradient("#ffffff", "#dbe7f7") })
		local HEAD = 62
		local banner = Ui.new("Frame", { Name = "Banner", Size = UDim2.new(1, 0, 0, HEAD), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = card }, { Ui.corner(22), Ui.gradient("#6cb6ff", "#2263d6") })
		-- Square off the banner's lower corners, then a dark line under it.
		Ui.new("Frame", { Name = "Square", Position = UDim2.new(0, 0, 1, -22), Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = banner }, { Ui.gradient("#3d86e6", "#2263d6") })
		Ui.new("Frame", { Name = "Rule", Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = Ui.LINE, BorderSizePixel = 0, ZIndex = 2, Parent = banner })
		Ui.new("Frame", { Name = "Gloss", Position = UDim2.fromOffset(18, 5), Size = UDim2.new(1, -36, 0, 5), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 2, Parent = banner }, { Ui.round() })
		Ui.text({ Text = "Welcome to Cartopia!", TextSize = 29, Stroke = 2.5, StrokeColor = Ui.LINE, Shadow = 3, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, HEAD - 10), ZIndex = 3, Parent = banner })
		Ui.text({ Text = "Tap a plot to fly over it", Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.MUTED, Position = UDim2.fromOffset(0, HEAD + 10), Size = UDim2.new(1, 0, 0, 20), Parent = card })

		-- What's picked: a raised white chip with a little plot block on its left.
		local CHIP = 70
		Ui.new("Frame", { Name = "PickedBase", Position = UDim2.fromOffset(16, HEAD + 42), Size = UDim2.new(1, -32, 0, CHIP), BackgroundColor3 = Color3.fromHex("#b4c7e2"), BorderSizePixel = 0, ZIndex = 1, Parent = card }, { Ui.corner(14), Ui.stroke(2, Color3.fromHex("#8aa3c7")) })
		local info = Ui.new("Frame", { Name = "Picked", Position = UDim2.fromOffset(16, HEAD + 38), Size = UDim2.new(1, -32, 0, CHIP), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 2, Parent = card }, { Ui.corner(14), Ui.stroke(2, Color3.fromHex("#8aa3c7")) })
		local mini = 46
		local miniSide = Ui.new("Frame", { Name = "MiniSide", Position = UDim2.fromOffset(12, 14), Size = UDim2.fromOffset(mini, mini - 4), BackgroundColor3 = darker(C.lawn, 0.32), BorderSizePixel = 0, Parent = info }, { Ui.corner(8), Ui.stroke(1.5, darker(C.lawn, 0.55)) })
		local miniTop = Ui.new("Frame", { Name = "MiniTop", Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(mini, mini - 4), BackgroundColor3 = if sel then C.lawn else C.taken, BorderSizePixel = 0, ZIndex = 2, Parent = info }, { Ui.corner(8), Ui.stroke(1.5, darker(C.lawn, 0.55)), SHADE:Clone() })
		local _ = miniSide
		local miniSign = Ui.new("Frame", { Name = "Sign", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(28, 12), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 4, Parent = miniTop }, { Ui.corner(3), Ui.stroke(1.5, Color3.fromHex("#8e2a20")) })
		Ui.new("Frame", { Name = "Post", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(3, 8), BackgroundColor3 = Color3.fromHex("#8d6e63"), BorderSizePixel = 0, ZIndex = 3, Parent = miniSign })
		local headline
		local isBest = sel ~= nil and best ~= nil and sel.i == best.i
		if sel then
			headline = if isBest then "Best spot" else plotName(sel.i)
		else
			headline = "Every plot is taken"
		end
		local tx = 12 + mini + 12
		local head = Ui.text({ Text = headline, TextSize = 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(tx, 20), Size = UDim2.new(1, -tx - 12, 0, 30), Parent = info })
		if isBest then
			local w = Ui.textWidth(headline, 24)
			local badge = Ui.new("Frame", { Name = "BestTag", Position = UDim2.fromOffset(tx + w + 8, 25), Size = UDim2.fromOffset(46, 20), BackgroundColor3 = Color3.fromHex("#c98a00"), BorderSizePixel = 0, Parent = info }, { Ui.corner(999), Ui.stroke(1.5, Color3.fromHex("#5c3d00")) })
			local f = Ui.new("Frame", { Name = "Face", Position = UDim2.fromOffset(0, -2), Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 2, Parent = badge }, { Ui.corner(999), Ui.stroke(1.5, Color3.fromHex("#5c3d00")), Ui.gradient("#fff09a", "#ffb800") })
			Ui.text({ Text = "BEST", TextSize = 14, TextColor3 = Color3.fromHex("#5c3d00"), Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = f })
		end
		-- One bold line, no grey detail under it; it counts the town in while it builds.
		note = head
		NOTE = headline

		-- One big green button on a deep dark-green base, and a small white one under it.
		local BTN_Y = HEAD + 38 + CHIP + 20
		local bShadow = Ui.button({ Name = "Build", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, BTN_Y + 6), Size = UDim2.new(1, -32, 0, 58), Parent = card }, if sel then "green" else "grey", function()
			if sel then
				claimPicked(sel.i)
			end
		end, {
			radius = 16,
			stroke = 3,
			drop = 6,
			dark = 1,
			strokeColor = Color3.fromHex(if sel then "#1d6b22" else "#90a4ae"),
			text = "Build my town here!",
			textSize = 25,
			textColor = if sel then Ui.WHITE else Color3.fromHex("#546e7a"),
			textShadow = if sel then 2.5 else nil,
			textStroke = if sel then 2 else nil,
			textStrokeColor = Color3.fromHex("#0f3d14"),
		})
		bShadow.BackgroundColor3 = Color3.fromHex(if sel then "#1d6b22" else "#90a4ae")
		local bStroke = bShadow:FindFirstChildOfClass("UIStroke")
		if bStroke then
			bStroke.Color = Color3.fromHex(if sel then "#0f3d14" else "#78909c")
			bStroke.Transparency = 0
		end
		local oShadow, other = Ui.button({ Name = "SurpriseButton", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, BTN_Y + 6 + 58 + 22), Size = UDim2.fromOffset(210, 36), Parent = card }, "white", function()
			mode = "fly"
			draw()
		end, { radius = 18, stroke = 2, drop = 4, dark = 1, flat = true, strokeColor = Color3.fromHex("#8aa3c7"), text = "Back to the view", textSize = 16, textColor = Ui.BLUE })
		oShadow.BackgroundColor3 = Color3.fromHex("#9fb5d6")
		local oStroke = oShadow:FindFirstChildOfClass("UIStroke")
		if oStroke then
			oStroke.Color = Color3.fromHex("#8aa3c7")
			oStroke.Transparency = 0
		end
		other.Name = "Back"
		Motion.pop(holder, 0.3, 0.85)
		threeD(false)
	end

	local function update()
		if me:GetAttribute("NeedsPlot") == true then
			TownCamera.setOverview(true)
			draw()
		elseif not busy then
			-- (While a claim is busy, claimNow lifts the map itself once the town has arrived.)
			if #shown > 0 then
				clear()
				TownCamera.setPaused(false)
				TownCamera.setOverview(false)
			end
			Picking.set(false)
		end
	end
	me:GetAttributeChangedSignal("NeedsPlot"):Connect(update)
	-- A turned phone or resized window lays the map out again.
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			if #shown > 0 and me:GetAttribute("NeedsPlot") == true then
				draw()
			end
		end)
	end
	-- Plots reach this device one by one as the player joins (the world streams in), so the
	-- picker draws again as each arrives (a lone player saw only the 8 that had come in by then,
	-- the rest as bare grass), and again whenever someone claims one while you look.
	local again = false
	local function redraw()
		if again then
			return
		end
		again = true
		task.delay(0.25, function()
			again = false
			if #shown > 0 and me:GetAttribute("NeedsPlot") == true then
				draw()
			end
		end)
	end
	local function watch(m: Instance)
		m:GetAttributeChangedSignal("Free"):Connect(redraw)
		m:GetAttributeChangedSignal("Index"):Connect(redraw)
		redraw()
	end
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		local plots = world and world:WaitForChild("Plots", 60)
		if not plots then
			return
		end
		for _, m in plots:GetChildren() do
			watch(m)
		end
		plots.ChildAdded:Connect(watch)
		if #shown == 0 then
			update()
		end
	end)
	update()
	-- (For previews: open the flat map as its button does.)
	return {
		map = function()
			mode = "map"
			draw()
		end,
	}
end

return Claim
