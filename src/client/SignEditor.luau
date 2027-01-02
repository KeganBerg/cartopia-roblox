--!strict
-- The sign editor: a player's own sign, in its style, colour and symbol, on the real front it will
-- hang on (shared/ShopSigns draws it). The businesses' menu opens it for a shop (Panels/Business);
-- anything else with a sign can too: the caller gives the front, the sign's pieces and the save.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local ShopSigns = require(Shared:WaitForChild("ShopSigns")) :: any
local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Detail = require(script.Parent.Detail) :: any

local SignEditor = {}

-- color: the picked one's place in Options.colors. tc / bg: its letters and board.
export type Look = { name: string, color: number, tc: string, bg: string, design: string, symbol: string }
export type Options = {
	look: { name: string, color: number, design: string, symbol: string },
	colors: { { tc: string, bg: string } },
	nameMax: number,
	nameLocked: boolean?, -- the name isn't this editor's to change (a crew's)
	symbols: boolean?, -- false: no SYMBOL tab (the badge is the caller's)
	front: { any }, -- what stands round the sign, as client/Farmland.make's pieces, facing -z
	sign: (Look) -> { any }, -- the sign's own pieces there
	view: { x: number, y: number, z: number, w: number }, -- the sign's middle, and how wide to frame
	tab: string?, -- the tab it opens on ("style")
	save: string, -- the button's words
	onSave: (Look) -> (),
	onBack: () -> (),
}

local TABS = { { id = "style", label = "STYLE" }, { id = "color", label = "COLOUR" }, { id = "symbol", label = "SYMBOL" } }
local GAP = 10

-- A small 3D picture of some pieces, seen square on: w x h studs round (0, y).
local function picture(parent: Instance, pieces: { any }, w: number, h: number): ViewportFrame
	local Farmland = require(script.Parent.Farmland) :: any
	local v = Instance.new("ViewportFrame")
	v.Name = "Picture"
	v.BackgroundTransparency = 1
	v.Ambient = Color3.fromRGB(190, 190, 195)
	v.LightColor = Color3.new(1, 1, 1)
	v.LightDirection = Vector3.new(0.5, -0.9, 1)
	for _, p in pieces do
		Farmland.make(p, CFrame.new()).Parent = v
	end
	local cam = Instance.new("Camera")
	cam.FieldOfView = 12
	local function fit()
		local size = v.AbsoluteSize
		local shape = if size.Y > 0 then size.X / size.Y else w / h
		local tall = math.max(h, w / shape)
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 0, -tall / 2 / math.tan(math.rad(6))), Vector3.zero)
	end
	fit()
	v:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	cam.Parent = v
	v.CurrentCamera = cam
	v.Parent = parent
	return v
end

local function placed(marks: { any }): { any }
	local out = {}
	ShopSigns.onto(out, marks, 0, 0, 0)
	return out
end

-- Fills `parent` with the editor. Returns a function that gives the look as it stands.
function SignEditor.mount(parent: GuiObject, o: Options): () -> Look
	local look: Look = { name = o.look.name, color = o.look.color, tc = "", bg = "", design = o.look.design, symbol = o.look.symbol }
	local function colour()
		local c = o.colors[look.color] or o.colors[1]
		look.tc, look.bg = c.tc, c.bg
	end
	colour()
	local left = Ui.new("Frame", { Name = "Left", BackgroundTransparency = 1, Size = UDim2.new(0.54, -GAP, 1, 0), Parent = parent })
	local right = Ui.new("Frame", { Name = "Right", BackgroundTransparency = 1, Position = UDim2.fromScale(0.54, 0), Size = UDim2.fromScale(0.46, 1), Parent = parent })

	-- ---- The front with its sign ----
	local stage = Ui.new("Frame", { Name = "Stage", BackgroundColor3 = Color3.fromHex("#8ec5ee"), ClipsDescendants = true, Position = UDim2.fromOffset(2, 64), Size = UDim2.new(1, -4, 1, -66), Parent = left }, { Ui.corner(16), Ui.stroke(3, Ui.LINE) })
	local view = Instance.new("ViewportFrame")
	view.Name = "Front"
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.LightDirection = Vector3.new(0.55, -0.8, 1)
	Ui.corner(16).Parent = view
	local cam = Instance.new("Camera")
	cam.FieldOfView = 24
	cam.Parent = view
	view.CurrentCamera = cam
	view.Parent = stage
	local Farmland = require(script.Parent.Farmland) :: any
	for _, p in o.front do
		Farmland.make(p, CFrame.new()).Parent = view
	end
	-- A slow look from side to side, so the letters stand off their board; close in on the hanging
	-- symbol, from across the sign, while that's being picked (near: 0 the whole front to 1).
	local tab = o.tab or "style"
	local hung: Vector3? = nil
	local function close(): number
		return if tab == "symbol" and look.symbol ~= "none" then 1 else 0
	end
	local near = close()
	local function aim(sway: number)
		local size = view.AbsoluteSize
		local shape = if size.Y > 0 then size.X / size.Y else 1.4
		local k = if hung then near else 0
		local side = if hung and hung.X > 0 then 1 else -1
		local mid = Vector3.new(o.view.x, o.view.y, o.view.z)
		if hung then
			mid = mid:Lerp(hung + Vector3.new(-side * 3.4, 0, 1), k)
		end
		local far = o.view.w * (1 - 0.5 * k) / shape / 2 / math.tan(math.rad(12))
		local turn = side * (0.2 + 0.68 * k) + sway
		cam.CFrame = CFrame.lookAt(mid + CFrame.Angles(0, turn, 0):VectorToWorldSpace(Vector3.new(0, -far * 0.06, -far)), mid)
	end
	if not Detail.low() then
		local from = os.clock()
		local conn = RunService.RenderStepped:Connect(function(dt)
			near += (close() - near) * (1 - math.exp(-6 * dt))
			aim(0.07 * math.sin((os.clock() - from) * 0.6))
		end)
		view.Destroying:Once(function()
			conn:Disconnect()
		end)
	else
		view:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			aim(0)
		end)
	end
	local sign: Model? = nil
	local function draw()
		local m = Instance.new("Model")
		m.Name = "OwnSign"
		for _, p in o.sign(look) do
			p.sign, p.live, p.signGlow = nil, nil, nil
			if p.lamp and (look.design == "neon" or look.design == "marquee") then
				p.c, p.m, p.lamp, p.tube = p.lamp, "Neon", nil, nil
			end
			if p.n == "RoundBoard" then
				hung = Vector3.new(p.u, p.y, p.v)
			end
			Farmland.make(p, CFrame.new()).Parent = m
		end
		if sign then
			sign:Destroy()
		end
		m.Parent = view
		sign = m
		if Detail.low() then
			near = close()
		end
		aim(0)
		-- (The lit ones at dusk, so they show what they do.)
		local dusk = look.design == "neon" or look.design == "marquee"
		stage.BackgroundColor3 = Color3.fromHex(if dusk then "#27305c" else "#8ec5ee")
		view.Ambient = if dusk then Color3.fromRGB(92, 92, 128) else Color3.fromRGB(170, 172, 180)
		view.LightColor = if dusk then Color3.fromRGB(110, 110, 150) else Color3.fromRGB(255, 250, 240)
	end
	draw()

	-- ---- Back, and the name ----
	local _, backFace = Ui.button({ Name = "Back", Size = UDim2.fromOffset(52, 50), Parent = left }, "menu", function()
		pcall(Sfx.click)
		o.onBack()
	end, { radius = 16, stroke = 3, drop = 4, strokeColor = Color3.fromHex("#9a5a00") })
	Icons.draw("back", backFace, 24, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	if o.nameLocked then
		Ui.text({ Name = "Name", Text = string.upper(look.name), TextSize = Ui.fitSize(string.upper(look.name), 28, 330, 14), FontFace = Ui.displayFont(28), TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(68, 0), Size = UDim2.new(1, -72, 0, 50), Parent = left })
	else
		local input = Ui.new("TextBox", {
			Name = "NameBox",
			PlaceholderText = "Type a name",
			Text = look.name,
			ClearTextOnFocus = false,
			FontFace = Ui.BODY,
			TextSize = 26,
			TextColor3 = Ui.INK,
			PlaceholderColor3 = Color3.fromHex("#8aa0b8"),
			BackgroundColor3 = Ui.WHITE,
			Position = UDim2.fromOffset(68, 2),
			Size = UDim2.new(1, -70, 0, 48),
			Parent = left,
		}, { Ui.corner(14), Ui.stroke(3, Ui.EDGE), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }) }) :: TextBox
		local typed = 0
		input:GetPropertyChangedSignal("Text"):Connect(function()
			if #input.Text > o.nameMax then
				input.Text = string.sub(input.Text, 1, o.nameMax)
				return
			end
			look.name = input.Text
			typed += 1
			local mine = typed
			task.delay(0.12, function()
				if mine == typed and view.Parent then
					draw()
				end
			end)
		end)
	end

	-- ---- The three things to pick ----
	local pages: { [string]: Frame } = {}
	local seg: Frame? = nil
	local tabs = {}
	for _, t in TABS do
		if t.id ~= "symbol" or o.symbols ~= false then
			table.insert(tabs, t)
		end
	end
	local function showTab()
		if seg then
			seg:Destroy()
		end
		seg = Ui.seg(right, { Name = "Tabs", Position = UDim2.fromOffset(0, 1), Size = UDim2.new(1, 0, 0, 50), TextSize = 20 }, tabs, tab, function(id)
			pcall(Sfx.click)
			tab = id
			showTab()
			if Detail.low() then
				near = close()
				aim(0)
			end
		end)
		for id, page in pages do
			page.Visible = id == tab
		end
	end
	-- One page of tiles, cols across; the picked one ringed.
	local function page(id: string, n: number, cols: number, picked: () -> number, fill: (number, TextButton) -> (), pick: (number) -> ())
		local rows = math.ceil(n / cols)
		local box = Ui.new("Frame", { Name = id, BackgroundTransparency = 1, Position = UDim2.fromOffset(3, 66), Size = UDim2.new(1, -6, 1, -66 - 78), Parent = right })
		pages[id] = box
		local rings: { UIStroke } = {}
		local tiles: { TextButton } = {}
		local function ring()
			for i, s in rings do
				local on = i == picked()
				local plain = tiles[i]:GetAttribute("Plain")
				-- (Round a colour the ring is navy: blue on the blue one didn't show.)
				s.Color, s.Thickness = if not on then Ui.EDGE elseif plain then Ui.BLUE else Ui.LINE, if on then 5 else 3
				if plain then
					tiles[i].BackgroundColor3 = if on then Ui.PICK else Ui.WHITE
				end
			end
		end
		for i = 1, n do
			local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
			local stroke = Ui.stroke(3, Ui.EDGE)
			local b = Ui.new("TextButton", {
				Name = `Pick{i}`,
				Text = "",
				AutoButtonColor = false,
				BackgroundColor3 = Ui.WHITE,
				Position = UDim2.new(c / cols, c * GAP / cols, r / rows, r * GAP / rows),
				Size = UDim2.new(1 / cols, -GAP * (cols - 1) / cols, 1 / rows, -GAP * (rows - 1) / rows),
				Parent = box,
			}, { Ui.corner(14), stroke })
			b:SetAttribute("NoMotion", true)
			b:SetAttribute("Plain", true)
			rings[i], tiles[i] = stroke, b
			fill(i, b)
			Ui.onTap(b, function()
				if i ~= picked() then
					pcall(Sfx.click)
					pick(i)
					ring()
					draw()
				end
			end)
		end
		ring()
	end

	page("style", #ShopSigns.DESIGNS, 2, function()
		for i, d in ShopSigns.DESIGNS do
			if d.id == look.design then
				return i
			end
		end
		return 0
	end, function(i, b)
		local d = ShopSigns.DESIGNS[i]
		-- (A little sign of each, in the same words and colours, so only the style differs.)
		local pic = picture(b, placed(ShopSigns.board({ name = "Shop", tc = "#ffffff", bg = if d.id == "neon" then "#ff3d7f" elseif d.id == "marquee" then "#c62828" elseif d.id == "wood" then "#8a5a36" else "#1f4e79", design = d.id }, 11, 4)), 11.6, 4.6)
		pic.Position, pic.Size = UDim2.fromOffset(8, 6), UDim2.new(1, -16, 1, -34)
		Ui.text({ Name = "Name", Text = d.name, TextSize = 18, Body = true, Weight = "heavy", TextColor3 = Ui.INK, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -5), Size = UDim2.new(1, 0, 0, 22), Parent = b })
	end, function(i)
		look.design = ShopSigns.DESIGNS[i].id
	end)
	page("color", #o.colors, 2, function()
		return look.color
	end, function(i, b)
		local c = o.colors[i]
		b:SetAttribute("Plain", nil)
		b.BackgroundColor3 = Color3.fromHex(c.bg)
		Ui.text({ Name = "Letters", Text = "ABC", TextSize = 28, TextColor3 = Color3.fromHex(c.tc), Size = UDim2.fromScale(1, 1), Parent = b })
	end, function(i)
		look.color = i
		colour()
	end)
	if o.symbols ~= false then
		page("symbol", #ShopSigns.SYMBOLS, 4, function()
			return table.find(ShopSigns.SYMBOLS, look.symbol) or 0
		end, function(i, b)
			local id = ShopSigns.SYMBOLS[i]
			if id == "none" then
				Ui.text({ Name = "None", Text = "NONE", TextSize = 18, Body = true, Weight = "heavy", TextColor3 = Ui.INK, Size = UDim2.fromScale(1, 1), Parent = b })
				return
			end
			local p = ShopSigns.symbol(id, 1, 0.1, "#1b2a4a")
			p.x, p.y, p.out = 0, 0, 0
			local pic = picture(b, placed({ p }), 1.05, 1.05)
			pic.AnchorPoint, pic.Position, pic.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.new(1, -14, 1, -14)
		end, function(i)
			look.symbol = ShopSigns.SYMBOLS[i]
		end)
	end
	showTab()

	Ui.buy({ Name = "Save", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 62), Parent = right }, o.save, "green", function()
		o.onSave(look)
	end, 26)
	return function()
		return look
	end
end

return SignEditor
