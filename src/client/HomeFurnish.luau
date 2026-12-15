--!strict
-- Going home and furnishing it (shared/Homes, server/Homes).
--
-- GO HOME (HOMES menu, the map's HOME button): the lift takes you straight to your flat (client/
-- Lifts.ride, client/HomeView builds the storey).
--
-- FURNISH: the camera lifts out over your flat with the storeys above it hidden, like a doll's
-- house. Pick a category and a piece along the bottom (its real 3D look, its price, how many you
-- have spare); a piece you don't have yet is bought first. It follows the mouse (or your finger)
-- on the floor, green where it fits, red where it doesn't; click or PLACE to put it down. Click a
-- piece in the flat to pick it: MOVE, TURN, PAINT, STORE (back to storage) or SELL (half back).
-- DONE puts the camera back.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Homes = require(Shared:WaitForChild("Homes")) :: any
local HomeTowers = require(Shared:WaitForChild("HomeTowers")) :: any
local HomeStreet = require(Shared:WaitForChild("HomeStreet")) :: any
local HomeRooms = require(Shared:WaitForChild("HomeRooms")) :: any
local HomeFurniture = require(Shared:WaitForChild("HomeFurniture")) :: any
local Game = Shared:WaitForChild("Game")
local store = require(Game.store) :: any
local Ui = require(script.Parent.Ui)
local HomeView = require(script.Parent.HomeView)
local HomePics = require(script.Parent.HomePics)
local Detail = require(script.Parent.Detail)

local HomeFurnish = {}

local me = Players.LocalPlayer

-- (While furnishing the HUD is put away: its own line under the title says it.)
local say: ((string) -> ())? = nil
local function toast(text: string)
	if say then
		say(text)
		return
	end
	local Hud = require(script.Parent:WaitForChild("Hud")) :: any
	if Hud.toast then
		Hud.toast(text)
	end
end

local function ask(op: string, a: any?, b: any?): (any, string?)
	local Panel = require(script.Parent:WaitForChild("Panels"):WaitForChild("Homes")) :: any
	return Panel.ask(op, a, b)
end

local function commas(n: number): string
	local s = tostring(math.floor(n))
	while true do
		local k
		s, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then
			break
		end
	end
	return s
end

local function root(): BasePart?
	local c = me.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- Your flat: its storey, the flat, its frame (floor frame) and whether you're standing in it.
local function mine(): (any, any, CFrame?, boolean)
	local id = HomeView.mine()
	if not id then
		return nil, nil, nil, false
	end
	local f, flat = HomeView.flat(id)
	if not f or not flat then
		return nil, nil, nil, false
	end
	local frame = CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0)
	local r = root()
	local inside = false
	if r then
		local p = frame:PointToObjectSpace(r.Position)
		local x, z = HomeTowers.toFlat(flat, p.X, p.Z)
		inside = math.abs(x) <= flat.w / 2 + 1 and z >= -8 and z <= flat.d + 1 and p.Y > -3 and p.Y < 14
	end
	return f, flat, frame, inside
end

-- Rides the lift to your flat. False (and says why) when you've no home here.
function HomeFurnish.goHome(): boolean
	-- Over a shop: straight up into it (client/HomeStreetView).
	local street = HomeStreet.find(HomeView.mine())
	if street then
		local c0 = me.Character
		local hum0 = c0 and c0:FindFirstChildOfClass("Humanoid")
		if hum0 and hum0.SeatPart then
			ask("leaveCar")
			for _ = 1, 20 do
				if not hum0.SeatPart then
					break
				end
				task.wait(0.1)
			end
		end
		local HomeStreetView = require(script.Parent:WaitForChild("HomeStreetView")) :: any
		local ok = false
		-- (Its building may still be streaming in round the flat.)
		local x, y, z = HomeStreet.inside(street)
		pcall(function()
			me:RequestStreamAroundAsync(Vector3.new(x, y, z), 5)
		end)
		for _ = 1, 30 do
			if HomeStreetView.enter(street) then
				ok = true
				break
			end
			task.wait(0.3)
		end
		if not ok then
			toast("🏠 Your home isn't open yet. Try again in a moment")
			return false
		end
		local TownCamera = require(script.Parent:WaitForChild("TownCamera")) :: any
		if not TownCamera.isWalking() then
			TownCamera.setWalking(true, true)
		end
		return true
	end
	local key, label, at = HomeView.where()
	if not key then
		toast("🏠 Rent a home at any HOMES desk in a city tower's lobby")
		return false
	end
	-- (Out of the car first: the lift's for people.)
	local c = me.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then
		ask("leaveCar")
		for _ = 1, 20 do
			if not hum.SeatPart then
				break
			end
			task.wait(0.1)
		end
	end
	local Lifts = require(script.Parent:WaitForChild("Lifts")) :: any
	if not Lifts.ride(key, label, at) then
		toast("🏠 Your home isn't open yet. Try again in a moment")
		return false
	end
	-- From the view over your town: on foot now, with the walking camera (as Warp's hub trip).
	local TownCamera = require(script.Parent:WaitForChild("TownCamera")) :: any
	if not TownCamera.isWalking() then
		TownCamera.setWalking(true, true)
	end
	return true
end

-- ---- Furnish mode -------------------------------------------------------------------------------

local active = false
local gui: ScreenGui? = nil
local view: any = nil -- the server's homes view (layout, spare, items)
local cat = "seats"
local placing: { id: string, r: number, x: number, z: number, index: number?, c: number }? = nil
local ghost: Model? = nil
local hiddenAbove: { [BasePart]: number } = {}
local hiddenItem: { [BasePart]: number } = {}
local selected: number? = nil
local conns: { RBXScriptConnection } = {}
local camWas: { any }? = nil
local redraw: () -> () = function() end

local function clearGhost()
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	for p, t in hiddenItem do
		if p.Parent then
			p.LocalTransparencyModifier = t
		end
	end
	table.clear(hiddenItem)
end

local boxes: { SelectionBox } = {}
local itemParts: (number) -> { BasePart }
-- A gold outline round the piece you picked.
local function outline(index: number?)
	for _, b in boxes do
		b:Destroy()
	end
	table.clear(boxes)
	if not index then
		return
	end
	for _, part in itemParts(index) do
		local b = Instance.new("SelectionBox")
		b.Adornee = part
		b.LineThickness = 0.06
		b.Color3 = Color3.fromHex("#ffc400")
		b.SurfaceTransparency = 1
		b.Parent = part
		table.insert(boxes, b)
	end
end

function itemParts(index: number): { BasePart }
	local id = HomeView.mine()
	local out = {}
	local folder = workspace:FindFirstChild("HomeView")
	if not folder or not id then
		return out
	end
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Item") == index and d:GetAttribute("Flat") == id then
			table.insert(out, d)
		end
	end
	return out
end

-- The piece being placed (or moved), drawn as a see-through ghost at (x, z) turned r.
local function drawGhost(f: any, flat: any, frame: CFrame)
	local p = placing
	if not p then
		return
	end
	if ghost then
		ghost:Destroy()
	end
	local it = Homes.item(p.id)
	if not it then
		return
	end
	local list = {}
	local oa, ob = HomeTowers.toFloor(flat, p.x, p.z)
	local k = HomeRooms.kit(list, oa, ob, flat.yaw + p.r * math.pi / 2, 1)
	HomeFurniture.draw(k, it, if it.tint then Homes.PAINT[p.c] else nil)
	local make = (require(script.Parent:WaitForChild("Interiors")) :: any).make
	local m = Instance.new("Model")
	m.Name = "FurnishGhost"
	for _, piece in list do
		local part = make(piece, frame)
		part.CanCollide = false
		part.CanQuery = false
		part.Transparency = math.max(part.Transparency, 0.25)
		part.Parent = m
	end
	local plan = HomeTowers.plan(flat, HomeTowers.storey(f))
	local fits = Homes.fits(plan, (view and view.layout) or {}, it, p.x, p.z, p.r, p.index)
	local h = Instance.new("Highlight")
	h.FillColor = Color3.fromHex(if fits then "#69f0ae" else "#ff5252")
	h.FillTransparency = 0.55
	h.OutlineColor = Color3.fromHex(if fits then "#00c853" else "#d50000")
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = m
	m.Parent = workspace
	ghost = m
end

-- Hides everything over your flat (the storeys above, their balconies) while you furnish it.
local function hideAbove(f: any, flat: any, frame: CFrame)
	local a, b = HomeTowers.toFloor(flat, 0, flat.d / 2 - 4)
	local centre = frame * CFrame.new(a, 11.5 + 300, b) * CFrame.Angles(0, flat.yaw, 0)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { me.Character :: any }
	for _, part in workspace:GetPartBoundsInBox(centre, Vector3.new(flat.w + 30, 600, flat.d + 40), params) do
		if part:IsA("BasePart") and not part:IsA("Terrain") and part.Position.Y - part.Size.Y / 2 > f.y + 11 and not hiddenAbove[part] then
			hiddenAbove[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
		end
	end
	-- (And the flat's own ceiling.)
	local folder = workspace:FindFirstChild("HomeView")
	if folder then
		for _, d in folder:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "FlatCeiling" or d.Name == "Ceiling" or d.Name == "CorridorCeiling" or d.Name == "HallCeiling") and not hiddenAbove[d] then
				local p = frame:PointToObjectSpace(d.Position)
				if math.abs(p.Y - 11.7) < 1 then
					hiddenAbove[d] = d.LocalTransparencyModifier
					d.LocalTransparencyModifier = 1
				end
			end
		end
	end
end

local function showAbove()
	for p, t in hiddenAbove do
		if p.Parent then
			p.LocalTransparencyModifier = t
		end
	end
	table.clear(hiddenAbove)
end

-- The floor point under the mouse / a touch, in the flat's frame (x, z), snapped to half studs.
local function pointAt(screen: Vector2, frame: CFrame, flat: any): (number?, number?)
	local cam = workspace.CurrentCamera
	if not cam then
		return nil, nil
	end
	local ray = cam:ViewportPointToRay(screen.X, screen.Y)
	local o = frame:PointToObjectSpace(ray.Origin)
	local d = frame:VectorToObjectSpace(ray.Direction)
	if math.abs(d.Y) < 1e-4 then
		return nil, nil
	end
	local t = (0.1 - o.Y) / d.Y
	if t <= 0 then
		return nil, nil
	end
	local hit = o + d * t
	local x, z = HomeTowers.toFlat(flat, hit.X, hit.Z)
	return math.floor(x * 2 + 0.5) / 2, math.floor(z * 2 + 0.5) / 2
end

local function stop()
	if not active then
		return
	end
	active = false
	outline(nil)
	pcall(HomeView.focus, nil)
	clearGhost()
	placing = nil
	selected = nil
	showAbove()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	if gui then
		gui:Destroy()
		gui = nil
	end
	local cam = workspace.CurrentCamera
	if cam and camWas then
		cam.CameraType = camWas[1]
		cam.FieldOfView = camWas[2]
	end
	camWas = nil
	local Hud = require(script.Parent:WaitForChild("Hud")) :: any
	say = nil
	local hudGui = me:FindFirstChild("PlayerGui") and (me :: any).PlayerGui:FindFirstChild("Cartopia")
	if hudGui then
		hudGui.Enabled = true
	end
	local _ = Hud
end

local function apply(res: any, why: string?): boolean
	if res then
		view = if res.view then res.view else res
		redraw()
		return true
	end
	if why then
		toast(why)
	end
	return false
end

-- Starts furnishing (you must be in your flat).
local function begin()
	local f, flat, frame, inside = mine()
	if not f or not frame then
		return
	end
	if not inside then
		toast("🏠 Step inside your home first")
		return
	end
	active = true
	local res = ask("state")
	view = res or { layout = {}, spare = {}, items = {} }
	-- The camera over the flat, outside its glass, looking down in.
	local cam = workspace.CurrentCamera
	camWas = { cam.CameraType, cam.FieldOfView }
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 50
	local span = math.max(flat.w, flat.d)
	local ea, eb = HomeTowers.toFloor(flat, 0, -span * 0.32)
	local la, lb = HomeTowers.toFloor(flat, 0, flat.d * 0.5)
	local eye = frame * Vector3.new(ea, span * 0.95 + 8, eb)
	local look = frame * Vector3.new(la, 0, lb)
	cam.CFrame = CFrame.lookAt(eye, look)
	-- (Built as if you were standing in it, wherever the camera is.)
	local fa, fb = HomeTowers.toFloor(flat, 0, flat.d / 2)
	HomeView.focus(frame * Vector3.new(fa, 6, fb))
	hideAbove(f, flat, frame)
	-- (Storeys rebuilt over it later are hidden too.)
	task.spawn(function()
		while active do
			task.wait(0.5)
			if active then
				hideAbove(f, flat, frame)
			end
		end
	end)
	-- Respawning ends it (the camera and HUD come back).
	table.insert(conns, me.CharacterRemoving:Connect(function()
		task.defer(stop)
	end))
	-- Keep the camera there (other camera scripts let go of a Scriptable camera).
	table.insert(conns, RunService.RenderStepped:Connect(function()
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable
		end
		cam.CFrame = CFrame.lookAt(eye, look)
	end))

	-- ---- The screen --------------------------------------------------------------------------
	local hudGui = (me :: any).PlayerGui:FindFirstChild("Cartopia")
	if hudGui then
		hudGui.Enabled = false
	end
	local sg = Instance.new("ScreenGui")
	sg.Name = "Furnish"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = 20
	sg.Parent = (me :: any).PlayerGui
	gui = sg
	local phone = Detail.phone()
	-- Everything is laid out for a 640-tall, 1100-wide screen (top rows end at 356, the cards
	-- take the bottom 266): smaller screens scale it all down so nothing meets.
	local scale = Ui.new("UIScale", { Scale = 1, Parent = sg })
	local function fit()
		local vp = cam.ViewportSize
		scale.Scale = math.clamp(math.min(vp.Y / 640, vp.X / 1100, if phone then 0.62 else 1), 0.4, 1)
	end
	fit()
	table.insert(conns, cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit))
	Ui.text({ Name = "Title", Text = "FURNISH", TextSize = 44, Stroke = 3.5, Shadow = 4, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(400, 56), Parent = sg })
	local note = Ui.text({ Name = "Note", Text = "", TextSize = 24, Stroke = 2.5, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 72), Size = UDim2.fromOffset(560, 32), Visible = false, Parent = sg })
	local noteN = 0
	say = function(text: string)
		noteN += 1
		local n = noteN
		note.Text = text
		note.Visible = true
		task.delay(3, function()
			if noteN == n then
				note.Visible = false
			end
		end)
	end
	-- Coins / gems.
	local purse = Ui.new("Frame", { Name = "Purse", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 18), Size = UDim2.fromOffset(220, 50), Parent = sg })
	local purseLabel = Ui.text({ Name = "Amount", Text = "", TextSize = 28, Stroke = 3, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromScale(1, 1), Parent = purse })
	Ui.button({ Name = "Done", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 78), Size = UDim2.fromOffset(200, 70), Parent = sg }, "green", function()
		stop()
	end, { text = "DONE", textSize = 34, textStroke = 3 })
	-- The tools down the left.
	-- (A row across the top left, so it stays clear of the item cards along the bottom even on a
	-- short phone screen: 140..236, paint 248..356, cards from 266 up off the bottom.)
	local tools = Ui.new("Frame", { Name = "Tools", BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 140), Size = UDim2.fromOffset(5 * 96 + 4 * 12, 96), Parent = sg }, {
		Ui.new("UIListLayout", { Padding = UDim.new(0, 12), FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local paintRow = Ui.new("Frame", { Name = "Paint", Visible = false, BackgroundColor3 = Ui.WHITE, Position = UDim2.fromOffset(20, 248), Size = UDim2.fromOffset(7 * 46 + 16, 2 * 46 + 16), Parent = sg }, {
		Ui.corner(16),
		Ui.stroke(3, Ui.LINE),
		Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(40, 40), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 8) }),
	})
	-- What's picked: a little label over the tools.
	local pickedLabel = Ui.text({ Name = "Picked", Text = "", TextSize = 22, Stroke = 2.5, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(20, 104), Size = UDim2.fromOffset(500, 32), Parent = sg })

	local function place()
		local p = placing
		if not p then
			return
		end
		local res, why
		if p.index then
			res, why = ask("move", p.index, { x = p.x, z = p.z, r = p.r })
		else
			res, why = ask("place", p.id, { x = p.x, z = p.z, r = p.r, c = p.c })
		end
		if apply(res, why) then
			placing = nil
			clearGhost()
		end
	end

	local function tool(order: number, name: string, icon: string, colours: string, fn: () -> ())
		local _, face = Ui.button({ Name = name, LayoutOrder = order, Size = UDim2.fromOffset(96, 96), Parent = tools }, colours, fn, { radius = 18, drop = 4 })
		Ui.text({ Text = icon, TextSize = 40, Size = UDim2.new(1, 0, 1, -22), Parent = face })
		Ui.text({ Text = name, TextSize = 15, Stroke = 2, Position = UDim2.new(0, 0, 1, -28), Size = UDim2.new(1, 0, 0, 24), Parent = face })
	end
	tool(1, "MOVE", "✋", "garage", function()
		local k = selected
		local lay = view and view.layout
		if not k or not lay or not lay[k] then
			toast("Click a piece in your home first")
			return
		end
		local p = lay[k]
		placing = { id = p.i, r = p.r, x = p.x, z = p.z, index = k, c = p.c }
		for _, part in itemParts(k) do
			hiddenItem[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
		end
		drawGhost(f, flat, frame)
	end)
	tool(2, "TURN", "🔄", "edit", function()
		if placing then
			placing.r = (placing.r + 1) % 4
			drawGhost(f, flat, frame)
			return
		end
		local k = selected
		local lay = view and view.layout
		if k and lay and lay[k] then
			local p = lay[k]
			apply(ask("move", k, { x = p.x, z = p.z, r = (p.r + 1) % 4 }))
		else
			toast("Click a piece in your home first")
		end
	end)
	tool(3, "PAINT", "🎨", "friends", function()
		paintRow.Visible = not paintRow.Visible
	end)
	tool(4, "STORE", "📦", "shop", function()
		local k = selected
		if not k then
			toast("Click a piece in your home first")
			return
		end
		selected = nil
		outline(nil)
		apply(ask("store", k))
	end)
	tool(5, "SELL", "💰", "red", function()
		local k = selected
		local lay = view and view.layout
		if not k or not lay or not lay[k] then
			toast("Click a piece in your home first")
			return
		end
		local id = lay[k].i
		selected = nil
		outline(nil)
		if apply(ask("store", k)) then
			apply(ask("sell", id))
		end
	end)
	if phone then
		Ui.button({ Name = "Place", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 160), Size = UDim2.fromOffset(200, 70), Parent = sg }, "garage", place, { text = "PLACE", textSize = 32, textStroke = 3 })
	end
	for i, hex in Homes.PAINT do
		Ui.button({ Name = `Paint{i}`, LayoutOrder = i, Size = UDim2.fromOffset(40, 40), Parent = paintRow }, "white", function()
			paintRow.Visible = false
			if placing then
				placing.c = i
				drawGhost(f, flat, frame)
				return
			end
			local k = selected
			if not k then
				toast("Click a piece in your home first")
				return
			end
			apply(ask("paint", k, i))
		end, { radius = 20, drop = 2 })
	end
	for _, b in paintRow:GetChildren() do
		local face = b:FindFirstChildWhichIsA("TextButton", true)
		local hex = Homes.PAINT[tonumber(string.sub(b.Name, 6)) or 1]
		if face and hex then
			for _, g in face:GetChildren() do
				if g:IsA("UIGradient") then
					g:Destroy()
				end
			end
			face.BackgroundColor3 = Color3.fromHex(hex)
		end
	end

	-- The bottom: category tabs and the pieces.
	local bottom = Ui.new("Frame", { Name = "Bottom", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 20, 1, -16), Size = UDim2.new(1, -40, 0, 250), Parent = sg })
	local tabs = Ui.new("Frame", { Name = "Tabs", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 56), Parent = bottom }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local row = Ui.new("ScrollingFrame", {
		Name = "Pieces",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 66),
		Size = UDim2.new(1, 0, 1, -66),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.X,
		Parent = bottom,
	}, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
		Ui.new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 2) }),
	})

	local function startPlacing(id: string)
		local it = Homes.item(id)
		if not it then
			return
		end
		selected = nil
		clearGhost()
		placing = { id = id, r = 0, x = 0, z = math.floor(flat.d / 2), index = nil, c = 11 }
		pickedLabel.Text = `PLACING: {string.upper(it.name)}`
		drawGhost(f, flat, frame)
	end

	redraw = function()
		local s = store.useGame.getState()
		purseLabel.Text = `💰 {commas(s.coins or 0)}   💎 {commas(s.bucks or 0)}`
		for _, c in tabs:GetChildren() do
			if not c:IsA("UIListLayout") then
				c:Destroy()
			end
		end
		for i, c in Homes.CATS do
			local on = c.id == cat
			local _, face = Ui.button({ Name = c.id, LayoutOrder = i, Size = UDim2.fromOffset(150, 50), Parent = tabs }, if on then "green" else "white", function()
				cat = c.id
				redraw()
			end, { radius = 14, drop = 3 })
			Ui.text({ Text = `{c.icon} {c.name}`, TextSize = 20, Stroke = if on then 2 else nil, TextColor3 = if on then Ui.WHITE else Ui.INK, Size = UDim2.fromScale(1, 1), Parent = face })
		end
		for _, c in row:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		local order = 0
		for _, it in Homes.ITEMS do
			if it.cat ~= cat then
				continue
			end
			order += 1
			local spare = (view and view.spare and view.spare[it.id]) or ((view and view.items and view.items[it.id]) or 0)
			local needs = Homes.itemNeeds(it.id, view and view.tier)
			local _, face = Ui.button({ Name = it.id, LayoutOrder = order, Size = UDim2.fromOffset(160, 166), Parent = row }, "white", function()
				if needs then
					toast(`🔒 {needs}`)
					return
				end
				if spare > 0 then
					startPlacing(it.id)
					return
				end
				local res, why = ask("buyItem", it.id)
				if apply(res, why) then
					startPlacing(it.id)
				end
			end, { radius = 16, drop = 4 })
			local picHolder = Ui.new("Frame", { Name = "Pic", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 6), Size = UDim2.new(1, -16, 0, 104), Parent = face })
			HomePics.item(picHolder, it.id, nil)
			Ui.text({ Name = "Name", Text = it.name, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Ui.INK, Position = UDim2.fromOffset(4, 108), Size = UDim2.new(1, -8, 0, 20), TextScaled = false, TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })
			Ui.text({ Name = "Price", Text = if needs then `🔒 {string.upper(it.home :: string)}` elseif spare > 0 then "PLACE" elseif it.gems then `💎 {it.gems}` else `💰 {commas(it.coins or 0)}`, TextSize = if needs then 18 else 22, Stroke = 2.5, Position = UDim2.fromOffset(4, 130), Size = UDim2.new(1, -8, 0, 30), Parent = face })
			if spare > 0 then
				local badge = Ui.new("Frame", { Name = "Have", BackgroundColor3 = Color3.fromHex("#2e7d32"), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 6, 0, -8), Size = UDim2.fromOffset(46, 28), Parent = face }, { Ui.corner(12), Ui.stroke(2, Ui.WHITE) })
				Ui.text({ Text = `x{spare}`, TextSize = 18, Size = UDim2.fromScale(1, 1), Parent = badge })
			end
		end
		if selected and view and view.layout and view.layout[selected] then
			local it = Homes.item(view.layout[selected].i)
			pickedLabel.Text = if it then `PICKED: {string.upper(it.name)}` else ""
		elseif not placing then
			pickedLabel.Text = ""
		end
	end
	redraw()

	-- ---- Mouse / touch on the flat -----------------------------------------------------------
	local function hover(screen: Vector2)
		local p = placing
		if not p then
			return
		end
		local x, z = pointAt(screen, frame, flat)
		if x and z and (x ~= p.x or z ~= p.z) then
			p.x, p.z = x, z
			drawGhost(f, flat, frame)
		end
	end
	local function click(screen: Vector2)
		if placing then
			hover(screen)
			if not phone then
				place()
			end
			return
		end
		-- Pick a piece of your furniture.
		local cam2 = workspace.CurrentCamera
		local ray = cam2:ViewportPointToRay(screen.X, screen.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		local folder = workspace:FindFirstChild("HomeView")
		if not folder then
			return
		end
		params.FilterDescendantsInstances = { folder }
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 600, params)
		local part = hit and hit.Instance
		local index = part and part:GetAttribute("Item")
		if part and type(index) == "number" and part:GetAttribute("Flat") == HomeView.mine() then
			selected = index
			outline(index)
			redraw()
		end
	end
	table.insert(conns, UserInputService.InputChanged:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			hover(Vector2.new(input.Position.X, input.Position.Y))
		end
	end))
	table.insert(conns, UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			click(Vector2.new(input.Position.X, input.Position.Y))
		elseif input.KeyCode == Enum.KeyCode.R and placing then
			placing.r = (placing.r + 1) % 4
			drawGhost(f, flat, frame)
		elseif input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Q then
			if placing then
				placing = nil
				clearGhost()
				redraw()
			end
		end
	end))
	-- Coins change as you buy.
	table.insert(conns, me.AncestryChanged:Connect(function()
		stop()
	end))
end

-- FURNISH: home first if you aren't there, then furnish.
function HomeFurnish.go()
	if active then
		return
	end
	local _, _, _, inside = mine()
	if inside then
		begin()
		return
	end
	if not HomeFurnish.goHome() then
		return
	end
	task.spawn(function()
		for _ = 1, 40 do
			task.wait(0.25)
			local _, _, _, now = mine()
			if now then
				task.wait(0.6)
				begin()
				return
			end
		end
	end)
end

function HomeFurnish.active(): boolean
	return active
end

return HomeFurnish
