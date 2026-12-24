--!strict
-- The lift's floor picker (client/Lifts opens it at a tower's lift with Hud.open("lift", arg)):
-- one big tile per floor, the roof at the top and the lobby at the bottom, each in its floor's
-- colour with its number and what's on it. The floor you're on is greyed out.
-- arg: { floors = { { label, name, kind } }, here = label, want = label?, pick = (index) -> () }
-- (index 0: the lobby; want: the floor a mission wants you on, starred and opened at).

local Ui = require(script.Parent.Parent.Ui)

local Lift = {}
Lift.id = "lift"

-- A floor's tile colours (Ui.COLORS) by what's on it.
local COLOURS = {
	lobby = "navy",
	offices = "garage",
	apartments = "shop",
	lofts = "edit",
	gym = "red",
	restaurant = "edit",
	lounge = "friends",
	garden = "green",
	penthouse = "gold",
	roof = "crates",
}

function Lift.open(ctx: any, arg: any): Instance
	local overlay, _, body = Ui.panel(ctx.gui, "Lift", { width = 520, height = 660, onClose = ctx.close })
	local scroll = Ui.new("ScrollingFrame", {
		Name = "Floors",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = body,
	}, {
		Ui.new("UIGridLayout", { CellSize = UDim2.new(1 / 3, -10, 0, 104), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
		Ui.new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 10) }),
	})
	-- Top floor first, the lobby last.
	local list = { { label = "G", name = "Lobby", kind = "lobby", index = 0 } }
	for i, f in arg.floors do
		table.insert(list, { label = f.label, name = f.name, kind = f.kind, index = i })
	end
	local n = #list
	for k, f in list do
		local here = f.label == arg.here
		local holder = Ui.new("Frame", { Name = `Floor{f.label}`, BackgroundTransparency = 1, LayoutOrder = n - k, Parent = scroll })
		local _, face = Ui.button({ Name = "Tile", Size = UDim2.new(1, 0, 1, -4), Parent = holder }, if here then "grey" else COLOURS[f.kind] or "garage", if here
			then nil
			else function()
				ctx.close()
				arg.pick(f.index)
			end, { radius = 16, flat = here })
		Ui.text({
			Name = "Number",
			Text = f.label,
			TextSize = 40,
			Position = UDim2.fromOffset(0, 6),
			Size = UDim2.new(1, 0, 0, 52),
			TextColor3 = if here then Color3.fromHex("#78909c") else Ui.WHITE,
			Stroke = if here then nil else 2.5,
			Parent = face,
		})
		-- (The floor a mission wants you on: a gold star and ring.)
		if f.label == arg.want and not here then
			Ui.stroke(4, Color3.fromHex("#ffd23f")).Parent = face
			Ui.text({ Name = "Star", Text = "⭐", TextSize = 26, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 4), Size = UDim2.fromOffset(30, 30), Parent = face })
		end
		Ui.text({
			Name = "What",
			Text = if here then "You are here" else f.name,
			TextSize = 17,
			Body = true,
			Position = UDim2.new(0, 6, 0, 58),
			Size = UDim2.new(1, -12, 0, 34),
			TextWrapped = true,
			TextColor3 = if here then Color3.fromHex("#546e7a") else Ui.WHITE,
			Parent = face,
		})
	end
	-- Start scrolled to the floor you're on.
	task.defer(function()
		local tile = scroll:FindFirstChild(`Floor{arg.want or arg.here}`) :: GuiObject?
		if tile then
			scroll.CanvasPosition = Vector2.new(0, math.max(0, tile.AbsolutePosition.Y - scroll.AbsolutePosition.Y - 120))
		end
	end)
	return overlay
end

return Lift
