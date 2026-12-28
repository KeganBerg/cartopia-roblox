--!strict
-- The car picker (Kegan, 2026-12-18: "the car button acts as a selector between their cars"): the
-- CARS button (or V) opens it out in the world, on foot or driving. Every car the player
-- owns is a chunky tile with its picture in its own paint, its name and its PI; tap one and it's
-- brought to the road beside you and you're in it (client/GetIn.spawn, shared/CarCall: 10 s
-- between calls), as the spawn menus of the big Roblox driving games do. Driving, the new car takes
-- the place of the one you're in. The car you're in says DRIVING; the one you left parked says
-- PARKED (tapping it brings it to you). Your race car wears its flag.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game:WaitForChild("store")) :: any
local data = require(Game:WaitForChild("data")) :: any
local raceCar = require(Game:WaitForChild("raceCar")) :: any
local Ui = require(script.Parent.Parent.Ui) :: any
local Kit = require(script.Parent.Parent.GarageKit) :: any
local Thumb = require(script.Parent.Parent.Thumb) :: any
local GetIn = require(script.Parent.Parent.GetIn) :: any

local MyCars = {}
MyCars.id = "mycars"
MyCars.relayout = function() end

local TILE_W = 156
local PHONE_W = 200
local TILE_H = 166
local GAP = 12
local PIC_H = 96
local FULL = 640 -- the panel at its tallest
local INK = Color3.fromHex("#1b2440")

-- The player's cars in picker order: the one you're in, the one parked, your race car, then the
-- fastest first (PI), then the oldest.
local function rows(s: any): { any }
	local out = {}
	local riding = GetIn.riding()
	local parked = GetIn.parked()
	local race = raceCar.raceCarOf(s.cars or {}, s.raceCar)
	for i, c in s.cars or {} do
		local d = data.carDef(c.model)
		if d and type(c.uid) == "string" then
			local ok, pi = pcall(data.performance, d, c.upgrades, c.mods)
			table.insert(out, {
				c = c,
				d = d,
				i = i,
				pi = if ok and type(pi) == "number" then pi else 0,
				rank = if c.uid == riding then 0 elseif c.uid == parked then 1 elseif race and c.uid == race.uid then 2 else 3,
				race = race ~= nil and c.uid == race.uid,
			})
		end
	end
	table.sort(out, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		if a.pi ~= b.pi then
			return a.pi > b.pi
		end
		return a.i < b.i
	end)
	return out
end

-- The biggest display size (max down to 12) at which `text` fits `width`.
local function fit(text: string, max: number, width: number): number
	local size = max
	while size > 12 and Ui.textWidth(text, size) > width do
		size -= 1
	end
	return size
end

-- A chip on a tile's picture: DRIVING (green) or PARKED (orange).
local function status(parent: Instance, text: string, top: string, bottom: string, edge: string)
	local w = math.ceil(Ui.textWidth(text, 14)) + 18
	local chip = Ui.new("Frame", {
		Name = "Status",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 6),
		Size = UDim2.fromOffset(w, 24),
		BackgroundColor3 = Ui.WHITE,
		ZIndex = 4,
		Parent = parent,
	}, { Ui.round(), Ui.gradient(top, bottom), Ui.new("UIStroke", { Thickness = 2, Color = Color3.fromHex(edge) }) })
	Ui.text({ Text = text, TextSize = 14, Stroke = 1.5, StrokeColor = Color3.fromHex(edge), Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = chip })
end

function MyCars.open(ctx: any): Instance
	local overlay, sheet, body, extras = Ui.panel(ctx.gui, "My Cars", { width = 4 * TILE_W + 3 * GAP + 28 + 12 + 6 + 20, height = FULL, onClose = ctx.close })

	-- The garage itself (upgrades, the showroom, crates): CARS opens this picker out in the world.
	Ui.buy({ Name = "Garage", LayoutOrder = 2, Size = UDim2.fromOffset(112, 38), Parent = extras }, "Garage", "garage", function()
		ctx.open("cars")
	end, 19)

	-- The wait till the next car can come, in the title bar while it counts down.
	local cool = Ui.new("Frame", { Name = "Cooldown", LayoutOrder = 1, Size = UDim2.fromOffset(96, 34), BackgroundColor3 = Ui.WHITE, Visible = false, Parent = extras }, {
		Ui.round(),
		Ui.gradient("#ffffff", "#e3ecf7"),
		Ui.new("UIStroke", { Thickness = 2.5, Color = Ui.LINE }),
	})
	local coolText = Ui.text({ Name = "Wait", Text = "", TextSize = 20, TextColor3 = INK, Size = UDim2.fromScale(1, 1), Parent = cool })

	local list = Ui.scroller({ Name = "List", Size = UDim2.fromScale(1, 1), Parent = body })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 2), Parent = list })
	local grid = Ui.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(TILE_W, TILE_H),
		CellPadding = UDim2.fromOffset(GAP, GAP + 2),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = list,
	})

	local s = store.useGame.getState()
	local all = rows(s)
	local riding = GetIn.riding()
	local parked = GetIn.parked()
	local busy = false

	-- Pictures are drawn as their tiles scroll into view (a big garage would be hundreds of 3D views).
	local pending: { { box: Frame, model: string, color: string } } = {}
	local function drawSeen()
		if #pending == 0 then
			return
		end
		local top = list.AbsolutePosition.Y - TILE_H
		local bottom = list.AbsolutePosition.Y + list.AbsoluteSize.Y + TILE_H
		for i = #pending, 1, -1 do
			local p = pending[i]
			local y = p.box.AbsolutePosition.Y
			if y >= top and y <= bottom then
				table.remove(pending, i)
				local pic = Thumb.new("Cars", p.model, UDim2.fromScale(1, 1), Color3.fromHex(p.color))
				pic.ZIndex = 3
				pic.Parent = p.box
			end
		end
	end

	local function pick(c: any)
		if busy then
			return
		end
		if c.uid == riding then
			ctx.toast("You're driving it")
			return
		end
		busy = true
		task.spawn(function()
			local ok = GetIn.spawn(c.uid, function(text: string)
				ctx.toast(text)
			end)
			busy = false
			if ok then
				ctx.close()
			end
		end)
	end

	for order, r in all do
		local c, d = r.c, r.d
		local mine = c.uid == riding
		local left = c.uid == parked
		local holder = Ui.new("Frame", { Name = c.uid, LayoutOrder = order, BackgroundTransparency = 1, Parent = list })
		local _, face = Ui.button({
			Name = "Tile",
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.new(1, 0, 1, -5),
			Parent = holder,
		}, "white", function()
			pick(c)
		end, { radius = 16, stroke = 3, drop = 5, soft = 4, dark = 0.3, strokeColor = if mine then Color3.fromHex("#2fae35") elseif left then Color3.fromHex("#f08a00") else nil })
		-- The picture, on a soft blue stage.
		local box = Ui.new("Frame", {
			Name = "Pic",
			Position = UDim2.fromOffset(8, 8),
			Size = UDim2.new(1, -16, 0, PIC_H),
			BackgroundColor3 = Ui.WHITE,
			ZIndex = 3,
			Parent = face,
		}, { Ui.corner(12), Ui.gradient("#eef5ff", "#cfe0f7") })
		table.insert(pending, { box = box, model = c.model, color = if type(c.color) == "string" then c.color else "#9e9e9e" })
		-- Its PI, as the garage's blue badge.
		local pi = Ui.new("Frame", { Name = "PI", Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(44, 26), ZIndex = 4, Parent = box }, {
			Ui.corner(8),
			Ui.gradient("#3d8bff", "#1e5fd0"),
			Ui.new("UIStroke", { Thickness = 1.5, Color = Color3.fromHex("#123d8a") }),
		})
		Ui.text({ Text = tostring(r.pi), TextSize = 16, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = pi })
		if mine then
			status(box, "DRIVING", "#8ef05c", "#2fae35", "#1b6e20")
		elseif left then
			status(box, "PARKED", "#ffc94d", "#f08a00", "#8a4b00")
		end
		if r.race then
			Kit.icon("flag", box, 24, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 6, 1, -4), ZIndex = 4 })
		end
		-- Its name, big and outlined: on one line when it fits, else on two.
		local nameW = TILE_W - 16
		local one = Ui.textWidth(d.name, 20) <= nameW
		Ui.text({
			Name = "CarName",
			Text = d.name,
			TextSize = if one then 20 else fit(d.name, 18, nameW * 1.8),
			TextWrapped = not one,
			TextColor3 = Ui.WHITE,
			Stroke = 2,
			Position = UDim2.fromOffset(8, PIC_H + 10),
			Size = UDim2.new(1, -16, 0, 44),
			ZIndex = 3,
			Parent = face,
		})
	end

	if #all == 0 then
		Ui.text({
			Text = "No cars yet",
			TextSize = 30,
			TextColor3 = INK,
			Size = UDim2.new(1, 0, 0, 60),
			Position = UDim2.fromScale(0, 0.3),
			Parent = body,
		})
		Ui.button({
			Name = "Showroom",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.3, 80),
			Size = UDim2.fromOffset(220, 54),
			Parent = body,
		}, "showroom", function()
			ctx.open("showroom")
		end, { text = "SHOWROOM", textSize = 22, textStroke = 0.6, stroke = 3, drop = 5, soft = 4, dark = 0.3 })
	end

	-- As many columns as fit (4 on a computer, 3 on a phone), the tiles stretched to fill the row
	-- edge to edge so it never sits off to one side.
	local laidW = -1
	local function columns()
		if list.AbsoluteSize.X == laidW then
			return
		end
		laidW = list.AbsoluteSize.X
		local hudScale = ctx.gui:FindFirstChildOfClass("UIScale")
		local k = if hudScale then hudScale.Scale else 1
		-- (Not laid out yet: the plain tiles until it is.)
		if laidW < TILE_W * k then
			grid.CellSize = UDim2.fromOffset(TILE_W, TILE_H)
			return
		end
		local w = laidW / math.max(k, 0.01) - 12 - list.ScrollBarThickness
		-- (On a phone, where the HUD is drawn small, bigger tiles: three to a row.)
		local tileW = if k < 0.8 then PHONE_W else TILE_W
		local n = math.max(1, math.floor((w + GAP) / (tileW + GAP)))
		-- Fewer cars than fit across: the panel narrows to them instead of leaving half of it empty
		-- (the list's new width brings this back round with that many columns).
		local want = math.max(2, #all)
		local limit = (sheet.Parent :: Instance):FindFirstChildOfClass("UISizeConstraint")
		if limit and want < n then
			limit.MaxSize = Vector2.new(want * tileW + (want - 1) * GAP + 28 + 12 + 6 + 20, limit.MaxSize.Y)
			MyCars.width = limit.MaxSize.X
		end
		-- And it's only as tall as its rows (or its "No cars yet").
		local lines = math.ceil(#all / n)
		Ui.fitPanel(sheet, if lines == 0 then 300 else lines * TILE_H + (lines - 1) * (GAP + 2) + 10 + 2, FULL)
		grid.CellSize = UDim2.new(1 / n, -math.ceil(GAP * (n - 1) / n) - math.ceil(list.ScrollBarThickness / n), 0, TILE_H)
	end
	columns()
	-- (For previews, which lay nothing out: tiles fitted to the size they set.)
	MyCars.list = list
	MyCars.width = nil
	MyCars.relayout = function()
		laidW = -1
		columns()
	end
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(drawSeen)
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		columns()
		drawSeen()
	end)
	task.defer(drawSeen)
	local beat
	beat = RunService.Heartbeat:Connect(function()
		if not overlay.Parent then
			beat:Disconnect()
			return
		end
		local wait = GetIn.coolLeft()
		cool.Visible = wait > 0
		if wait > 0 then
			Ui.setText(coolText, `WAIT {math.ceil(wait)}s`)
		end
		-- (The first frames: the grid has its size only once laid out.)
		columns()
		drawSeen()
	end)
	return overlay
end

return MyCars
