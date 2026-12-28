--!strict
-- The notebook for the night at the Velora Motor Museum (shared/MotorNight): the sixteen cars, the ones
-- that don't fit what you've been told crossed out, and what the four exhibits who know something said;
-- over the page, a floor plan with the halls that are done ticked off. client/MotorNight opens it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local M = require(Shared:WaitForChild("MotorMuseum")) :: any
local Night = require(Shared:WaitForChild("MotorNight")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any

local MotorBook = {}

local INK = Color3.fromHex("#1a1024")
local PAPER, OLD, LINE = Color3.fromHex("#fffaf0"), Color3.fromHex("#e4d6b8"), Color3.fromHex("#c9b68c")
local PURPLE, TAN, GOLD, PINK, RED, GREEN = Color3.fromHex("#4a2a72"), Color3.fromHex("#85745c"), Color3.fromHex("#ffd97a"), Color3.fromHex("#ff5f86"), Color3.fromHex("#c4425a"), Color3.fromHex("#4fae6a")

local saved: any = nil
local showing: (() -> ())? = nil

-- What each says, short: true, not true.
local SHORT = {
	{ "Has a roof", "Has no roof" },
	{ "8 cylinders", "4 cylinders" },
	{ "Built before 1950", "Built after 1950" },
	{ "White-wall tires", "Plain black tires" },
}

local function picture(car: number, parent: Instance, faded: boolean)
	local MotorKit = require(script.Parent.Parent.MotorKit) :: any
	local world, cam = MotorKit.face({ model = `car{car}`, groups = { "body", "lamps", "wheel1", "wheel2", "wheel3", "wheel4" }, eye = { 22, 15, -28 }, at = { 0, 3.1, 0 } })
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Car"
	vp.BackgroundTransparency = 1
	vp.Position, vp.Size = UDim2.fromOffset(6, 10), UDim2.new(1, -12, 1, -32)
	vp.Ambient = Color3.fromRGB(200, 196, 204)
	vp.LightColor = Color3.fromRGB(255, 246, 232)
	vp.LightDirection = Vector3.new(-0.7, -1, 0.7)
	vp.ImageTransparency = if faded then 0.62 else 0
	cam.FieldOfView = 25
	world.Parent = vp
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
end

-- shape: "tall" (a phone held upright) has what they said under the cars, two by two, not beside them;
-- "wide" (a phone on its side) has the cars eight to a row, that under them in one, and all of it larger.
local function cars(page: Instance, s: any, shape: string)
	local tall, wide = shape == "tall", shape == "wide"
	local W, H, GAP = if wide then 131 else 135, if wide then 124 else 97, if wide then 10 else 8
	local across = if wide then 8 else 4
	local small = if wide then 23 else 20
	for car, e in M.EXHIBITS do
		local fits = Night.fits(car, s.facts)
		local x, y = (car - 1) % across * (W + GAP), math.floor((car - 1) / across) * (H + GAP)
		local f = Ui.new("Frame", { Name = `Car{car}`, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(W, H), BackgroundColor3 = if fits then PAPER else OLD, Parent = page }, { Ui.corner(12), Ui.stroke(if fits then 3.5 else 2, if fits then PINK else LINE) })
		picture(car, f, not fits)
		if fits then
			Ui.text({ Name = "Year", Text = tostring(e.year), Body = true, TextSize = small, TextColor3 = INK, Stroke = 0, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4), Size = UDim2.fromOffset(64, small + 2), ZIndex = 4, Parent = f })
			Ui.text({ Name = "Says", Text = `{e.cylinders} cylinders`, Body = true, TextSize = small, TextColor3 = INK, Stroke = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -3), Size = UDim2.new(1, 0, 0, small + 2), ZIndex = 3, Parent = f })
		else
			for _, r in { -1, 1 } do
				Ui.new("Frame", { Name = "Cross", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(92, 5), Rotation = r * 36, BackgroundColor3 = RED, BackgroundTransparency = 0.1, ZIndex = 3, Parent = f }, { Ui.corner(3) })
			end
		end
		Ui.text({ Name = "Number", Text = tostring(car), TextSize = if wide then 22 else 18, TextColor3 = if fits then GOLD else OLD, Stroke = 2, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(8, 4), Size = UDim2.fromOffset(38, if wide then 24 else 20), ZIndex = 4, Parent = f })
	end
	for i, h in Night.HALLS do
		local fact = s.facts[i]
		local at, size = Vector2.new(4 * (W + GAP) + 6, (i - 1) * (H + GAP)), Vector2.new(164, H)
		if tall then
			size = Vector2.new(2 * W + GAP, 84)
			at = Vector2.new((i - 1) % 2 * (size.X + GAP), 4 * (H + GAP) + 6 + math.floor((i - 1) / 2) * (size.Y + GAP))
		elseif wide then
			size = Vector2.new(2 * W + GAP, 86)
			at = Vector2.new((i - 1) * (size.X + GAP), 2 * (H + GAP))
		end
		local f = Ui.new("Frame", { Name = h.id, Position = UDim2.fromOffset(at.X, at.Y), Size = UDim2.fromOffset(size.X, size.Y), BackgroundColor3 = if fact ~= nil then PURPLE else TAN, Parent = page }, { Ui.corner(12), Ui.stroke(3, INK) })
		Ui.text({ Name = "Who", Text = h.who, TextSize = if tall or wide then 29 else 23, TextColor3 = if fact ~= nil then GOLD else Ui.WHITE, Position = UDim2.fromOffset(4, size.Y / 2 - 31), Size = UDim2.new(1, -8, 0, 30), Parent = f })
		Ui.text({ Name = "Said", Text = if fact ~= nil then SHORT[i][if fact then 1 else 2] else h.name, Body = true, TextSize = if tall or wide then 25 else 19, TextColor3 = Ui.WHITE, Stroke = 0, Position = UDim2.fromOffset(4, size.Y / 2 + 2), Size = UDim2.new(1, -8, 0, 26), Parent = f })
	end
end

-- The floor plan, the street doors at the foot of it. (a, l): where you are. shape: as for `cars`; the plan's
-- drawn out to fill the page, so its lettering has room.
local function plan(page: Instance, s: any, a: number, l: number, width: number, top: number, shape: string)
	local wide = shape == "wide"
	-- (Px a stud across, and down.)
	local K = if wide then 3.05 elseif shape == "tall" then 1.88 else 2.4
	local KL = if wide then 1.5 elseif shape == "tall" then 2.3 else 1.62
	local size = if wide then 25 else 22
	local W, H = 2 * M.A * K, (M.L1 - M.L0) * KL
	local x0, y0 = (width - W) / 2, top
	local function room(name: string, a0: number, a1: number, l0: number, l1: number, colour: Color3): Frame
		return Ui.new("Frame", { Name = name, Position = UDim2.fromOffset(x0 + (a0 + M.A) * K, y0 + (l0 - M.L0) * KL), Size = UDim2.fromOffset((a1 - a0) * K, (l1 - l0) * KL), BackgroundColor3 = colour, Parent = page }, { Ui.corner(10), Ui.stroke(3, INK) })
	end
	local function sign(f: Frame, y: number, name: string, who: string?, done: boolean)
		local deep = if string.find(name, "\n") then 48 else size + 2
		Ui.text({ Name = "Room", Text = name, TextSize = size, TextColor3 = if done then Ui.WHITE else GOLD, Position = UDim2.new(0, 2, 0, y), Size = UDim2.new(1, -4, 0, deep), ZIndex = 4, Parent = f })
		if who then
			Ui.text({ Name = "Who", Text = if done then "Done!" else who, Body = true, TextSize = size - 1, TextColor3 = Ui.WHITE, Stroke = 0, Position = UDim2.new(0, 2, 0, y + deep), Size = UDim2.new(1, -4, 0, size + 1), ZIndex = 4, Parent = f })
		end
	end
	local D = s.done
	local function colour(i: number): Color3
		return if D[i] then GREEN else PURPLE
	end
	local ring = room("Ring", -M.A, M.A, M.L0, M.L1, colour(4))
	if shape ~= "tall" then
		-- (Side by side: there's no room for two lines at the foot of it.)
		local y = H - 39
		Ui.text({ Name = "Room", Text = "Ring Gallery", TextSize = size, TextColor3 = if D[4] then Ui.WHITE else GOLD, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0, 0, 0, y), Size = UDim2.new(0.5, 50, 0, size + 2), ZIndex = 4, Parent = ring })
		Ui.text({ Name = "Who", Text = if D[4] then "Done!" else "Pip", Body = true, TextSize = size - 1, TextColor3 = Ui.WHITE, Stroke = 0, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0.5, 62, 0, y), Size = UDim2.new(0.5, -64, 0, size + 2), ZIndex = 4, Parent = ring })
	else
		sign(ring, H - 62, "Ring Gallery", "Pip", D[4])
	end
	sign(room("Engine", -M.IN_A, M.IN_A, M.IN_L0, -50, colour(2)), if wide then 9 else 14, "Engine Hall", "Big Six", D[2])
	sign(room("Lights", -M.IN_A, -48, -50, M.IN_L1, colour(1)), if shape == "tall" then 16 else 26, if shape ~= "tall" then "Hall of Lights" else "Hall of\nLights", "The Duchess", D[1])
	sign(room("Crash", 48, M.IN_A, -50, M.IN_L1, colour(3)), 26, "Crash Lab", "The Bumps", D[3])
	sign(room("Rotunda", -48, 48, -50, M.IN_L1, Color3.fromHex("#7a5a2e")), 26, "The Rotunda", nil, false)
	local x, y = x0 + (math.clamp(a, -M.A, M.A) + M.A) * K, y0 + (math.clamp(l, M.L0, M.L1) - M.L0) * KL
	Ui.new("Frame", { Name = "You", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = PINK, ZIndex = 6, Parent = page }, { Ui.corner(9), Ui.stroke(3, Ui.WHITE) })
end

-- s: the night's state (shared/MotorNight.decode). (a, l): where the player is in the block.
function MotorBook.card(ctx: any, s: any, a: number, l: number, map: boolean?)
	local cam = workspace.CurrentCamera
	local tall = cam ~= nil and cam.ViewportSize.Y > cam.ViewportSize.X
	-- (A phone on its side: short, and wide to make up for it.)
	local wide = not tall and cam ~= nil and cam.ViewportSize.Y < 500
	local shape = if tall then "tall" elseif wide then "wide" else "side"
	local W, H = if tall then 622 elseif wide then 1176 else 800, if tall then 754 elseif wide then 484 else 566
	local top, foot0 = if wide then 56 else 62, if wide then 62 else 66
	local overlay, face = Puzzle.card(ctx, W, H)
	Puzzle.clearTopbar(overlay, W, H)
	local title = Kit.title(face, "Which one is the fake?", if wide then 8 else 12, if wide then 36 else 32)
	local page = Ui.new("Frame", { Name = "Page", BackgroundTransparency = 1, Position = UDim2.fromOffset(29, top), Size = UDim2.new(1, -58, 0, H - top - foot0 - (if wide then 8 else 18)), Parent = face })
	local closed = false
	local function close()
		if not closed then
			closed = true
			showing = nil
			Kit.dismiss(overlay :: any)
		end
	end
	showing = close
	local over = map == true
	local foot: Frame
	local draw: () -> ()
	function draw()
		page:ClearAllChildren()
		foot:ClearAllChildren()
		Ui.setText(title, if over then "Museum map" else "Which one is the fake?")
		if over then
			plan(page, s, a, l, W - 58, if wide then 0 else 6, shape)
		else
			cars(page, s, shape)
		end
		local function turn()
			over = not over
			draw()
		end
		if wide then
			-- (Larger, for a thumb.)
			Kit.button(foot, if over then "Cars" else "Map", -88, 0, 164, 54, "garage", turn, 26)
			Kit.button(foot, "Got it", 88, 0, 164, 54, "green", close, 26)
		else
			Kit.buttons(foot, 0, {
				{ text = if over then "Cars" else "Map", kind = "garage", go = turn },
				{ text = "Got it", kind = "green", go = close },
			})
		end
	end
	foot = Ui.new("Frame", { Name = "Foot", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, H - foot0), Size = UDim2.new(1, 0, 0, 60), Parent = face }) :: Frame
	draw()
end

function MotorBook.show(s: any, a: number, l: number)
	if saved and not showing then
		MotorBook.card(saved, s, a, l)
	end
end
function MotorBook.up(): boolean
	return showing ~= nil
end
function MotorBook.shut()
	if showing then
		showing()
	end
end
function MotorBook.start(ctx: any)
	saved = ctx
end

return MotorBook
