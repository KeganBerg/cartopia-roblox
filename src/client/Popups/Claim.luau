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
					label.Text = `Building your town… {math.floor(100 * done / total)}%`
				end
				task.wait(0.2)
			end
		end)
		local ok = Remote.social("claim", i)
		waiting = false
		local label = note
		if label then
			label.Text = NOTE
		end
		busy = false
		if ok then
			clear()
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
	local busyLabel: TextLabel? = nil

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

	local function claimPicked(i: number?)
		task.spawn(function()
			local ok = claimNow(i)
			if ok then
				confetti()
			end
		end)
	end

	draw = function()
		clear()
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
		Ui.new("Frame", { Name = "Ground", BorderSizePixel = 0, BackgroundColor3 = C.field, Size = UDim2.fromScale(1, 1), Parent = gui }, {
			Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C.sky), ColorSequenceKeypoint.new(0.18, Color3.fromHex("#c9e7a0")), ColorSequenceKeypoint.new(0.32, C.field), ColorSequenceKeypoint.new(1, Color3.fromHex("#7f9a3b")) }) }),
		})

		-- Layout: the map and a card beside it (wide screens) or under it (tall ones), between
		-- the HUD along the top and the screen's foot. The HUD is drawn at 1280x800 and shrunk to
		-- fit, as Hud does, to no less than 0.55; the card shrinks with it.
		-- The screen the GUI is drawn on (the camera's view can be bigger than it, which pushed
		-- the board's bottom row off the screen on a computer).
		local cam = workspace.CurrentCamera
		local view = gui.AbsoluteSize
		if (view.X < 2 or view.Y < 2) and cam then
			view = cam.ViewportSize
		end
		local hs = math.clamp(math.min(view.X / 1280, view.Y / 800), 0.55, 1)
		-- Clear of the HUD's top middle (town name, MY CARS, the goal tracker end near 110).
		local top, foot = 120 * hs, 16 * hs
		local CARD_W, CARD_H = 330, 250
		local wide = view.X >= view.Y * 1.15
		local side, mapAt, cardAt
		if wide then
			side = math.max(120, math.min(view.Y - top - foot, view.X - (CARD_W + 60) * hs))
			local total = side + (CARD_W + 24) * hs
			local x0 = (view.X - total) / 2
			-- With room either side, the board sits in the middle of the screen (under the town
			-- name) and the card beside it.
			if (view.X - side) / 2 >= (CARD_W + 48) * hs then
				x0 = (view.X - side) / 2
			end
			mapAt = Vector2.new(x0, top + (view.Y - top - foot - side) / 2)
			cardAt = Vector2.new(x0 + side + 24 * hs, mapAt.Y + (side - CARD_H * hs) / 2)
		else
			side = math.max(120, math.min(view.X - 24, view.Y - top - foot - (CARD_H + 16) * hs))
			mapAt = Vector2.new((view.X - side) / 2, top)
			cardAt = Vector2.new((view.X - CARD_W * hs) / 2, top + side + 12 * hs)
		end

		-- The board: a lawn with a dark rim and a soft drop.
		Ui.new("Frame", { Name = "Drop", Position = UDim2.fromOffset(mapAt.X + 4, mapAt.Y + 7), Size = UDim2.fromOffset(side, side), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.72, BorderSizePixel = 0, Parent = gui }, { Ui.corner(18) })
		local board = Ui.new("Frame", {
			Name = "Board",
			Position = UDim2.fromOffset(mapAt.X, mapAt.Y),
			Size = UDim2.fromOffset(side, side),
			BackgroundColor3 = C.board,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			Parent = gui,
		}, { Ui.corner(18), Ui.stroke(4, C.edge) })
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
		-- Trees in the corners between the roads (always the same ones).
		local rng = Random.new(7)
		local cell = pitch
		for gx = -rings, rings do
			for gz = -rings, rings do
				for _ = 1, 3 do
					local cx = gx * cell + (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(0.33, 0.43) * cell
					local cz = gz * cell + (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(0.33, 0.43) * cell
					local r = rng:NextNumber(90, 150)
					local t = rect(board, "Tree", cx, cz, r, r, Color3.fromHex(TREES[rng:NextInteger(1, #TREES)]), 2)
					Ui.corner(999).Parent = t
				end
			end
		end
		-- Roads with a dashed middle line.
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
		-- The hub: a round plaza with a pond in the middle.
		local plaza = rect(board, "Hub", 0, 0, 640, 640, C.plaza, 5)
		Ui.corner(999).Parent = plaza
		Ui.stroke(2, C.edge, 0.3).Parent = plaza
		local pond = rect(plaza, "Pond", 0, 0, 0, 0, C.water, 6)
		pond.Position = UDim2.fromScale(0.5, 0.5)
		pond.Size = UDim2.fromScale(0.42, 0.42)
		Ui.corner(999).Parent = pond
		local small = side < 330

		local selRing: Frame? = nil
		for _, l in lots do
			local free = l.free
			local lot = rect(board, `Plot{l.i}`, l.o.X, l.o.Z, 1020, 1020, if free then C.lawn else C.taken, 5)
			Ui.corner(10).Parent = lot
			Ui.stroke(2, if free then C.lawnEdge else Color3.fromHex("#b39b62"), 0.2).Parent = lot
			local px = 1020 * k
			if free then
				-- A little "for sale" sign on a post (words on it where there's room for them).
				local sw, sh = math.max(14, px * 0.46), math.max(8, px * 0.2)
				local sign = Ui.new("Frame", { Name = "Sign", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(sw, sh), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 7, Parent = lot }, { Ui.corner(3), Ui.stroke(1.5, Color3.fromHex("#b23a2e")) })
				Ui.new("Frame", { Name = "Post", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(math.max(2, px * 0.04), math.max(4, px * 0.14)), BackgroundColor3 = Color3.fromHex("#8d6e63"), BorderSizePixel = 0, ZIndex = 6, Parent = sign })
				if sh >= 14 then
					Ui.text({ Text = "FOR SALE", Body = true, TextSize = math.floor(math.min(sh * 0.62, sw / 6.2)), TextColor3 = Color3.fromHex("#c0392b"), Size = UDim2.fromScale(1, 1), ZIndex = 8, Parent = sign })
				end
				local tap = Ui.new("TextButton", { Name = "Tap", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 9, Parent = lot })
				tap.Activated:Connect(function()
					if picked ~= l.i then
						picked = l.i
						draw()
					end
				end)
				if best and l.i == best.i then
					local star = Ui.text({ Text = "⭐", TextSize = math.floor(math.max(10, px * 0.22)), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 2, 0, -2), Size = UDim2.fromOffset(math.max(12, px * 0.3), math.max(12, px * 0.3)), ZIndex = 10, Parent = lot })
					star.Name = "Best"
				end
			else
				-- Rooftops of the town built there, and its owner.
				local r2 = Random.new(l.i * 31 + 5)
				for _ = 1, 5 do
					local roof = Ui.new("Frame", { Name = "Roof", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(r2:NextNumber(0.2, 0.8), r2:NextNumber(0.2, 0.8)), Size = UDim2.fromOffset(px * r2:NextNumber(0.14, 0.22), px * r2:NextNumber(0.14, 0.22)), BackgroundColor3 = Color3.fromHex(ROOFS[r2:NextInteger(1, #ROOFS)]), BorderSizePixel = 0, ZIndex = 6, Parent = lot }, { Ui.corner(3) })
					roof.Rotation = 0
				end
				local tag = Ui.new("Frame", { Name = "Owner", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.new(1, -6, 0, math.max(12, px * 0.28)), BackgroundColor3 = Ui.INK, BackgroundTransparency = 0.1, BorderSizePixel = 0, ZIndex = 8, Parent = lot }, { Ui.corner(6) })
				local face = math.max(12, px * 0.28)
				if l.owner and l.owner > 0 then
					Ui.new("ImageLabel", { Name = "Face", Image = `rbxthumb://type=AvatarHeadShot&id={l.owner}&w=48&h=48`, BackgroundColor3 = Color3.fromHex("#d8e6f5"), Size = UDim2.fromOffset(face, face), ZIndex = 9, Parent = tag }, { Ui.corner(999) })
				end
				Ui.text({ Text = if friends[l.owner or 0] then `💛 {l.name}` else l.name, TextSize = math.floor(math.max(8, math.min(face * 0.62, 16))), TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(face + 3, 1), Size = UDim2.new(1, -face - 5, 1, -2), ZIndex = 9, Parent = tag })
			end
			if sel and l.i == sel.i then
				local ring = Ui.new("Frame", { Name = "Picked", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 10, 1, 10), BackgroundTransparency = 1, ZIndex = 11, Parent = lot }, { Ui.corner(14), Ui.stroke(if small then 2.5 else 4, C.pick) })
				selRing = ring
			end
		end
		-- The picked plot's ring breathes a little.
		if selRing then
			local ring = selRing
			local stroke = ring:FindFirstChildOfClass("UIStroke")
			Motion.loop(ring, function(t)
				ring.Size = UDim2.new(1, 10 + math.sin(t * 4) * 3, 1, 10 + math.sin(t * 4) * 3)
				if stroke then
					stroke.Transparency = 0.15 + 0.25 * (0.5 + 0.5 * math.sin(t * 4))
				end
			end)
		end

		-- The card: welcome, what's picked, and one big button.
		local holder = Ui.new("Frame", { Name = "CardHolder", Position = UDim2.fromOffset(cardAt.X, cardAt.Y), Size = UDim2.fromOffset(CARD_W, CARD_H), BackgroundTransparency = 1, Parent = gui })
		Ui.new("UIScale", { Scale = hs, Parent = holder })
		local _, card = Ui.shadowed({ Name = "Card", Size = UDim2.fromScale(1, 1), Parent = holder }, { radius = 20, stroke = 3, drop = 6, dark = 0.3, color = Ui.SHEET })
		Ui.text({ Text = "Welcome to Cartopia!", TextSize = 26, TextColor3 = Ui.INK, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 30), Parent = card })
		Ui.text({ Text = "Pick a spot for your town", Body = true, TextSize = 15, TextColor3 = Color3.fromHex("#607d8b"), Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 20), Parent = card })
		local info = Ui.new("Frame", { Name = "Picked", Position = UDim2.fromOffset(16, 78), Size = UDim2.new(1, -32, 0, 66), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = card }, { Ui.corner(12), Ui.stroke(2, Ui.EDGE) })
		local headline, detail
		if sel then
			local friend = friendNear(sel)
			headline = if best and sel.i == best.i then "⭐ Best spot" else `Plot {sel.i + 1}`
			detail = if friend then `Next to {friend.name}'s town` elseif (sel.o.Magnitude <= pitch * 1.5) then "Right by the Hub" else "Room to grow on the edge of the map"
		else
			headline, detail = "Every plot is taken", "Look out for one coming free"
		end
		Ui.text({ Text = headline, TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 26), Parent = info })
		busyLabel = Ui.text({ Text = detail, Body = true, TextSize = 14, TextColor3 = Color3.fromHex("#607d8b"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 36), Size = UDim2.new(1, -28, 0, 20), Parent = info })
		note = busyLabel
		NOTE = detail
		Ui.buy({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 158), Size = UDim2.new(1, -32, 0, 56), Parent = card }, "🏡 Build my town here", if sel then "green" else "grey", function()
			if sel then
				claimPicked(sel.i)
			end
		end, 22)
		local other = Ui.new("TextButton", { Name = "Surprise", Text = "or let us pick one for you", FontFace = Ui.BODY, TextSize = 14, TextColor3 = Ui.BLUE, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 220), Size = UDim2.fromOffset(240, 22), Parent = card })
		other.Activated:Connect(function()
			claimPicked(nil)
		end)
		Motion.pop(holder, 0.3, 0.85)
		threeD(false)
	end

	local function update()
		if me:GetAttribute("NeedsPlot") == true then
			TownCamera.setOverview(true)
			draw()
		elseif #shown > 0 then
			clear()
			TownCamera.setOverview(false)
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
	-- Others claiming while you look: their plots turn into town names.
	local plots = workspace:FindFirstChild("World") and (workspace :: any).World:FindFirstChild("Plots")
	if plots then
		for _, m in plots:GetChildren() do
			m:GetAttributeChangedSignal("Free"):Connect(function()
				if me:GetAttribute("NeedsPlot") == true then
					draw()
				end
			end)
		end
	end
	update()
end

return Claim
