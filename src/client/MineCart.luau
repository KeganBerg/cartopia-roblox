--!strict
-- An ore cart of Canary Deep with the player in it (shared/MineTrack has the ride's rules, shared/
-- MineKit draws the cart): its place on the rails, the brass canary on its corner, the camera behind,
-- the buttons (left, right, BRAKE, HOP) and the keys that do the same. client/Mine and client/MineDeep
-- start it, step it every frame and hear what happens on the way. The car on the ride out goes the
-- same way: `car` puts it on the rails in the cart's place.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Kit = require(Shared:WaitForChild("MineKit")) :: any
local Track = require(Shared:WaitForChild("MineTrack")) :: any
local HeadTitles = require(Shared:WaitForChild("HeadTitles")) :: any
local Motion = require(script.Parent.Motion) :: any
local SandKit = require(script.Parent.SandKit) :: any
local Mixer = require(script.Parent.Sounds.Mixer) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local TownCamera = require(script.Parent.TownCamera) :: any
local Ui = require(script.Parent.Ui) :: any

local Cart = {}

local player = Players.LocalPlayer
local INK = Color3.fromHex("#1b1f24")
local GOLD = Color3.fromHex("#ffb72e")
local DIM = Color3.fromHex("#4a4540")

export type Input = { side: string?, brake: boolean, hop: boolean }
export type Opts = {
	parent: Instance, -- what the cart is built in
	frame: CFrame, -- the room's
	ride: any?, -- shared/MineTrack's; nil when `pose` says where it is
	pose: ((dt: number, input: Input) -> (number, number, number, number, number, number))?, -- u, y, v, yaw, climb, how far it's hopped
	follow: ((dt: number) -> ())?, -- a friend's cart: moves `ride` to where theirs is, in place of the rules
	view: ((at: CFrame) -> (CFrame, number?))?, -- a camera of its own
	seat: number?, -- 1 at the front, 2 behind
	car: (() -> Model?)?, -- the car, in place of the cart
	bird: boolean?,
	go: string?, -- what the HOP button says
	still: boolean?, -- it waits to be let go: there's nothing to brake
	sides: boolean?, -- its left and right always count, not only near a switch
	sings: (() -> boolean?)?, -- whether the canary sings, when it isn't the ride's to say
	event: (string, string?) -> (),
	leave: () -> (),
}
type On = {
	o: Opts, cart: { any }, cage: { any }, bird: { any }, car: Model?, glow: PointLight?, lens: SpotLight?,
	at: CFrame, yaw: number, first: boolean, gui: any, links: { RBXScriptConnection }, t: number, shake: number,
	left: boolean, right: boolean, brake: boolean, hopAt: number, side: string?, roll: Sound?, sang: number, moving: boolean, lean: number, last: number, rolled: boolean,
}
local on: On? = nil

function Cart.active(): boolean
	return on ~= nil
end
-- Where the cart is (its rails' top).
function Cart.at(): CFrame?
	return if on then on.at else nil
end
-- Its headlamp's light.
function Cart.lens(): SpotLight?
	return if on then on.lens else nil
end
function Cart.shake(k: number)
	if on and not Motion.reduced() then
		on.shake = math.max(on.shake, k)
	end
end

-- ---- Its buttons -------------------------------------------------------------------------------------------------

local function button(parent: Instance, name: string, text: string, size: number, key: string?): any
	local b = Ui.new("TextButton", { Name = name, Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(size, size), BackgroundColor3 = INK, BackgroundTransparency = 0.12, ClipsDescendants = true, ZIndex = 20, Parent = parent }, { Ui.corner(math.floor(size * 0.26)), Ui.stroke(3, Ui.WHITE, 0.1) })
	local fill = Ui.new("Frame", { Name = "Heat", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.fromHex("#ff6a3a"), ZIndex = 20, Parent = b }, { Ui.corner(math.floor(size * 0.26)) })
	local label = Ui.text({ Name = "Word", Text = text, TextSize = if #text <= 3 then math.floor(size * 0.36) else math.floor(size * 0.27), Position = UDim2.fromOffset(0, if key then -8 else 0), Size = UDim2.fromScale(1, 1), ZIndex = 21, Parent = b })
	if key then
		Ui.text({ Name = "Key", Text = key, Body = true, TextSize = 14, TextColor3 = Color3.fromHex("#ffffff"), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -7), Size = UDim2.new(1, 0, 0, 16), ZIndex = 21, Parent = b })
	end
	return { b = b, fill = fill, label = label, size = size, scale = Ui.new("UIScale", { Parent = b }) }
end
-- An arrowhead drawn from two bars, for the switch buttons.
local function arrow(b: any, side: number)
	for _, s in { -1, 1 } do
		Ui.new("Frame", { Name = "Arrow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, s * b.size * 0.115 - (if b.b:FindFirstChild("Key") then 6 else 0)), Size = UDim2.fromOffset(b.size * 0.4, b.size * 0.13), Rotation = -s * side * 45, BackgroundColor3 = Ui.WHITE, ZIndex = 21, Parent = b.b }, { Ui.corner(5) })
	end
end

-- touch: thumb buttons in the corners; else a row of keys along the foot.
function Cart.hud(root: Instance, touch: boolean, go: string, still: boolean?): any
	local gui = Ui.new("Frame", { Name = "MineHud", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = root })
	local g: any = { root = gui }
	local s = if touch then 92 else 74
	g.left = button(gui, "Left", "", s, if touch then nil else "A")
	g.right = button(gui, "Right", "", s, if touch then nil else "D")
	arrow(g.left, -1)
	arrow(g.right, 1)
	g.brake = button(gui, "Brake", "BRAKE", if touch then 96 else 84, if touch then nil else "S")
	g.hop = button(gui, "Hop", go, if touch then 112 else 84, if touch then nil else "SPACE")
	local function put(b: any, ax: number, x: UDim2)
		b.b.AnchorPoint = Vector2.new(ax, 1)
		b.b.Position = x
	end
	if touch then
		put(g.left, 0, UDim2.new(0, 22, 1, -26))
		put(g.right, 0, UDim2.new(0, 22 + s + 14, 1, -26))
		put(g.hop, 1, UDim2.new(1, -22, 1, -26))
		put(g.brake, 1, UDim2.new(1, -22 - 112 - 14, 1, -26))
	else
		put(g.left, 1, UDim2.new(0.5, -12 - 84 - 10, 1, -22))
		put(g.brake, 1, UDim2.new(0.5, -5, 1, -22))
		put(g.hop, 0, UDim2.new(0.5, 5, 1, -22))
		put(g.right, 0, UDim2.new(0.5, 12 + 84 + 10, 1, -22))
	end
	if still then
		g.brake.b.Visible = false
		if not touch then
			put(g.left, 1, UDim2.new(0.5, -42 - 10, 1, -22))
			put(g.hop, 0.5, UDim2.new(0.5, 0, 1, -22))
			put(g.right, 0, UDim2.new(0.5, 42 + 10, 1, -22))
		end
	end
	g.word = Ui.text({ Name = "Word", Text = "", TextSize = if touch then 34 else 38, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 118), Size = UDim2.new(1, -240, 0, 46), Stroke = 3, ZIndex = 22, Parent = gui })
	local leave = Ui.new("TextButton", { Name = "Leave", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(104, 46), BackgroundColor3 = Color3.fromHex("#e0574f"), ZIndex = 20, Parent = gui }, { Ui.corner(14), Ui.stroke(2.5, INK) })
	Ui.text({ Text = "LEAVE", TextSize = 21, Size = UDim2.fromScale(1, 1), ZIndex = 21, Parent = leave })
	g.leave = leave
	-- How much of a vein's dug, over the buttons.
	g.dig = Ui.new("Frame", { Name = "Dig", Visible = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if touch then -46 else -122), Size = UDim2.fromOffset(240, 22), BackgroundColor3 = INK, ZIndex = 20, Parent = gui }, { Ui.corner(11), Ui.stroke(2.5, INK) })
	g.dug = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromHex("#ff8fe0"), ZIndex = 21, Parent = g.dig }, { Ui.corner(11) })
	return g
end

-- What passes between the camera and the cart (arrows, hammers, props, beams) thins out as it goes by,
-- so nothing covers the screen. By name: the rock round the ride stays.
local THROUGH = { "^Arrow", "^Set%u", "^Stamp", "^Hammer", "^Cam%u", "^Signal", "^Lantern", "^Lamp[PAB]", "^Split%u", "^Notch", "^Crack", "^Flume", "^WheelA", "^WheelB", "^WheelL", "^WheelT", "^WheelRim", "^Paddle", "^Trestle", "^Sign%u", "^LineShaft", "^Shaft", "^Pulley", "^Stalactite", "^DrownedProp", "^FallenProp", "^WarnPost", "^Gap[MP]", "^Bin", "^Crystal", "^Bent" }
local passes: { [string]: boolean } = {}
local function lets(name: string): boolean
	local p = passes[name]
	if p == nil then
		p = false
		for _, k in THROUGH do
			if string.find(name, k) then
				p = true
				break
			end
		end
		passes[name] = p
	end
	return p == true
end
Cart.lets = lets
-- How far p is from a part's box.
local function off(part: BasePart, p: Vector3): number
	local q, s = part.CFrame:PointToObjectSpace(p), part.Size / 2
	return Vector3.new(math.max(0, math.abs(q.X) - s.X), math.max(0, math.abs(q.Y) - s.Y), math.max(0, math.abs(q.Z) - s.Z)).Magnitude
end
-- Whether it's in the way of a camera at `eye` watching `to`.
function Cart.blocks(part: BasePart, eye: Vector3, to: Vector3): boolean
	if (part.CFrame.Position - eye).Magnitude > part.Size.Magnitude / 2 + (to - eye).Magnitude + 4 then
		return false
	end
	if off(part, eye) < 6 then
		return true
	end
	for i = 1, 7 do
		if off(part, eye:Lerp(to, i / 8)) < 1.8 then
			return true
		end
	end
	return false
end
-- What goes as one: a big arrow or hammer fades whole when any of it is in the way, never in pieces
-- (Studio, 2026-12-28). Each part to all of its thing's parts.
local wholes: { [BasePart]: { BasePart } } = setmetatable({}, { __mode = "k" }) :: any
function Cart.whole(list: { any })
	local all: { BasePart } = {}
	for _, b in list do
		if lets(b.part.Name) then
			table.insert(all, b.part)
			wholes[b.part] = all
		end
	end
end
local faded: { [BasePart]: number } = {}
local near: { BasePart } = {}
local looked = 0
local wasEye: Vector3? = nil
local function clearView(c: On, eye: Vector3, to: Vector3, dt: number)
	-- (And of where it's about to be: at full speed a post was through the camera before it had faded.)
	local go = if wasEye and not c.first then (eye - wasEye) / math.max(dt, 1e-3) * 0.22 else Vector3.zero
	wasEye = eye
	if go.Magnitude > 24 then
		go = go.Unit * 24
	end
	looked -= dt
	if looked <= 0 then
		looked = 0.4
		near = {}
		for _, d in c.o.parent:GetDescendants() do
			if d:IsA("BasePart") and lets(d.Name) and (d.CFrame.Position - to).Magnitude < 90 then
				table.insert(near, d)
			end
		end
	end
	local hit: { [any]: boolean } = {}
	for _, p in near do
		if p.Parent and (Cart.blocks(p, eye, to) or Cart.blocks(p, eye + go, to + go)) then
			hit[wholes[p] or p] = true
		end
	end
	for _, p in near do
		if p.Parent then
			local was = faded[p] or 0
			-- (What glows still glows through that: gone, or it seems to float.)
			local want = if not hit[wholes[p] or p] then 0 elseif p.Material == Enum.Material.Neon then 1 else 0.88
			if was ~= want then
				local now = was + (want - was) * (1 - math.exp(-16 * dt))
				if math.abs(now - want) < 0.02 then
					now = want
				end
				p.LocalTransparencyModifier = now
				faded[p] = if now > 0 then now else nil
			end
		end
	end
	for p in faded do
		if not p.Parent then
			faded[p] = nil
		end
	end
end
-- Your avatar hidden while you're in the car, as in any car of the game (server/Drive): it stood through
-- the car's floor, its legs hanging out under it in the air (Studio, 2026-12-28).
local unseen: { [Instance]: number } = {}
local bare: Model? = nil
function Cart.hide(character: Model?, hidden: boolean, later: number?)
	if hidden and character then
		for _, d in character:GetDescendants() do
			if (d:IsA("BasePart") or d:IsA("Decal")) and unseen[d] == nil and (d :: any).Transparency < 1 then
				unseen[d] = (d :: any).Transparency;
				(d :: any).Transparency = 1
			end
		end
		-- (And its titles and its aura, which would float about the car: shared/HeadTitles, client/Auras.)
		bare = character
		character:SetAttribute(HeadTitles.UNSEEN, true)
	elseif not hidden then
		for d, was in unseen do
			(d :: any).Transparency = was
		end
		table.clear(unseen)
		local who = bare
		bare = nil
		if who then
			-- (Those once the camera's back behind you, or a crystal of it fills the screen; and not between
			-- one car and the next.)
			task.delay(later or 1, function()
				if bare ~= who then
					who:SetAttribute(HeadTitles.UNSEEN, nil)
				end
			end)
		end
	end
end
local function unfade()
	for p in faded do
		p.LocalTransparencyModifier = 0
	end
	faded, near, looked = {}, {}, 0
end

local WORD = { text = "", colour = "", till = 0 }
-- A few big words over the ride for `secs`.
function Cart.say(text: string, colour: string?, secs: number?)
	WORD.text, WORD.colour, WORD.till = text, colour or "#ffffff", os.clock() + (secs or 1.6)
end

-- What the ride wants next, for the words and the button that glows: "hop", "brake", "dig" or nil.
function Cart.next(r: any): string?
	local e = r.g.edges[r.edge]
	-- (Gem Rush's gems in the air: client/GemRush.)
	for _, s in (r.glints and r.glints[r.edge]) or {} do
		local d = s - r.s
		if d > 0 and d < math.max(9, r.v * 0.42) then
			return "hop"
		end
	end
	for _, q in e.things do
		local d = q.s - r.s
		if q.k == "gap" and d > 0 and d < math.max(9, r.v * 0.5) then
			return "hop"
		elseif q.k == "hammer" or q.k == "wheel" then
			d -= Track.HALF
			if d > 0 and d < 34 then
				local _, safe = Track.stamp(q, r.t + d / math.max(r.v, 14))
				if not safe then
					return "brake"
				end
			end
		elseif q.k == "bend" and d < 24 and r.s < q.e and r.v > q.max then
			return "brake"
		elseif q.k == "vein" and not r.got[q.id] and d < 26 and r.s < q.e - 4 then
			-- (Slow enough, but short of them: let it roll on.)
			return if d <= 0 or r.v >= Track.DIG_SPEED then "dig" else "roll"
		end
	end
	return nil
end
-- Whether left and right do anything here.
function Cart.switching(r: any): boolean
	local e = r.g.edges[r.edge]
	if e.L then
		return true
	end
	for _, q in e.things do
		if q.k == "split" and q.s + Track.FORK.from > r.s and q.s - r.s < 260 then
			return true
		end
	end
	return false
end

-- ---- Getting in, getting out -----------------------------------------------------------------------------------------

local function press(c: On, what: string, down: boolean)
	if what == "left" then
		c.left = down
		c.side = if down then "L" else c.side
	elseif what == "right" then
		c.right = down
		c.side = if down then "R" else c.side
	elseif what == "brake" then
		c.brake = down
	elseif what == "hop" and down then
		c.hopAt = os.clock()
	end
	if down and (what == "left" or what == "right") then
		c.o.event("side", c.side)
	end
end
-- (For the tests: a key pressed.)
function Cart.press(what: string, down: boolean)
	if on then
		press(on, what, down)
	end
end
local KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.A] = "left", [Enum.KeyCode.Left] = "left", [Enum.KeyCode.DPadLeft] = "left", [Enum.KeyCode.ButtonL1] = "left",
	[Enum.KeyCode.D] = "right", [Enum.KeyCode.Right] = "right", [Enum.KeyCode.DPadRight] = "right", [Enum.KeyCode.ButtonR1] = "right",
	[Enum.KeyCode.S] = "brake", [Enum.KeyCode.Down] = "brake", [Enum.KeyCode.ButtonX] = "brake", [Enum.KeyCode.ButtonL2] = "brake",
	[Enum.KeyCode.Space] = "hop", [Enum.KeyCode.W] = "hop", [Enum.KeyCode.Up] = "hop", [Enum.KeyCode.ButtonA] = "hop",
}

function Cart.free()
	local _, root, humanoid = SandKit.body()
	if humanoid then
		humanoid.PlatformStand = false
		pcall(function()
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end)
	end
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
end

function Cart.stop()
	local c = on
	if not c then
		return
	end
	on = nil
	unfade()
	-- (Notices keep off the ride, and don't slip in between two rooms of it: client/Notices.)
	task.delay(2.5, function()
		if not on then
			player:SetAttribute("MineRide", nil)
		end
	end)
	for _, l in c.links do
		l:Disconnect()
	end
	if c.gui then
		c.gui.root:Destroy()
	end
	if c.roll then
		c.roll:Destroy()
	end
	for _, list in { c.cart, c.cage, c.bird } do
		for _, b in list do
			b.part:Destroy()
		end
	end
	if c.car then
		c.car:Destroy()
		Cart.hide(nil, false)
	end
	WORD.till = 0
	player:SetAttribute("FullScreenUi", nil)
	GuiService.TouchControlsEnabled = true
	Cart.free()
	local cam = workspace.CurrentCamera
	if cam then
		cam.FieldOfView = 70
		cam.CameraType = Enum.CameraType.Custom
	end
	TownCamera.follow()
end

local function split(list: { any }): ({ any }, { any })
	local cage, bird = {}, {}
	for _, b in list do
		table.insert(if b.tag == "bird" then bird else cage, b)
	end
	return cage, bird
end
-- The cart's parts, not to be bumped into.
function Cart.build(parent: Instance, at: CFrame, bird: boolean?): ({ any }, { any }, { any })
	local cart = SandKit.parts(Kit.cart(), at, parent)
	local cage, song = {}, {}
	if bird ~= false then
		local K = Kit.CAGE_AT
		cage, song = split(SandKit.parts(Kit.canary(), at * CFrame.new(K[1], K[2], K[3]), parent))
	end
	for _, list in { cart, cage, song } do
		for _, b in list do
			b.part.CanCollide, b.part.CanQuery, b.part.CanTouch = false, false, false
		end
	end
	return cart, cage, song
end

function Cart.start(o: Opts)
	Cart.stop()
	local cart, cage, bird = {}, {}, {}
	if not o.car then
		cart, cage, bird = Cart.build(o.parent, o.frame, o.bird)
	end
	local c: On = {
		o = o, cart = cart, cage = cage, bird = bird, car = nil, glow = nil, lens = nil, at = o.frame, yaw = 0, first = true, gui = nil, links = {}, t = 0, shake = 0,
		left = false, right = false, brake = false, hopAt = -1, side = nil, roll = nil, sang = 0, moving = false, lean = 0, last = 0, rolled = false,
	}
	for _, b in cart do
		if b.tag == "lens" then
			local l = Instance.new("SpotLight")
			l.Angle, l.Range, l.Brightness = 78, 60, 2.6
			l.Color = Color3.fromHex("#ffe6b0")
			l.Face = Enum.NormalId.Right
			l.Parent = b.part
			c.lens = l
		end
	end
	if bird[1] then
		c.glow = SandKit.glow(bird[1].part, "#ffe05a", 16, 0)
	end
	on = c
	if o.car then
		c.car = o.car()
		if c.car then
			Cart.hide(player.Character, true)
		end
	end
	player:SetAttribute("FullScreenUi", true)
	player:SetAttribute("MineRide", true)
	local root = SandKit.hud()
	if root then
		local touch = UserInputService.TouchEnabled
		local g = Cart.hud(root, touch, o.go or "HOP", o.still)
		c.gui = g
		for name, b in { left = g.left, right = g.right, brake = g.brake, hop = g.hop } do
			local held: InputObject? = nil
			table.insert(c.links, b.b.InputBegan:Connect(function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
					held = input
					press(c, name, true)
				end
			end))
			-- (Let go anywhere, a thumb slid off it included.)
			table.insert(c.links, UserInputService.InputEnded:Connect(function(input: InputObject)
				if held and (input == held or input.UserInputType == Enum.UserInputType.MouseButton1) then
					held = nil
					press(c, name, false)
				end
			end))
		end
		table.insert(c.links, g.leave.Activated:Connect(function()
			pcall(Sfx.click)
			o.leave()
		end))
	end
	table.insert(c.links, UserInputService.InputBegan:Connect(function(input: InputObject)
		local what = KEYS[input.KeyCode]
		if what and not UserInputService:GetFocusedTextBox() then
			press(c, what, true)
		end
	end))
	table.insert(c.links, UserInputService.InputEnded:Connect(function(input: InputObject)
		local what = KEYS[input.KeyCode]
		if what then
			press(c, what, false)
		end
	end))
	table.insert(c.links, UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 and math.abs(input.Position.X) > 0.6 then
			local side = if input.Position.X < 0 then "L" else "R"
			if side ~= c.side then
				press(c, if side == "L" then "left" else "right", true)
			end
		end
	end))
end

-- Straight to wherever it is now, without the camera swinging round to it.
function Cart.cut()
	if on then
		on.first = true
	end
end

-- ---- Every frame --------------------------------------------------------------------------------------------------------

local function ease(k: number, dt: number): number
	return 1 - math.exp(-k * dt)
end

-- Somebody in a cart: standing at its front, or behind.
function Cart.stand(at: CFrame, seat: number, root: BasePart, humanoid: Humanoid): CFrame
	return at * CFrame.new(0, 1.75 + humanoid.HipHeight + root.Size.Y / 2, if seat == 2 then 2.4 else -1.1)
end

local wanted: string? = nil
-- The button to glow this frame, when there's no ride to say.
function Cart.want(what: string)
	wanted = what
end

local function paint(c: On, r: any?, dt: number)
	local g = c.gui
	if not g then
		return
	end
	local want = if r and r.mode == "ride" and not c.o.follow then Cart.next(r) else wanted
	wanted = nil
	local now = os.clock()
	local lit = c.o.sides == true or (r ~= nil and Cart.switching(r))
	local pick = if r then r.pick else nil
	for name, b in { L = g.left, R = g.right } do
		b.b.BackgroundColor3 = if lit and pick == name then GOLD elseif lit then INK else DIM
		b.b.BackgroundTransparency = if lit then 0.08 else 0.45
	end
	local beat = 1 + 0.07 * math.sin(now * 13)
	g.hop.b.BackgroundColor3 = if want == "hop" then GOLD else INK
	g.hop.scale.Scale = if want == "hop" then beat else 1
	g.brake.b.BackgroundColor3 = if r and r.hot then Color3.fromHex("#c0392b") elseif want == "brake" or want == "dig" then GOLD else INK
	g.brake.scale.Scale = if want == "brake" or want == "dig" then beat else 1
	g.brake.fill.Size = UDim2.fromScale(1, if r then r.heat else 0)
	g.dig.Visible = r ~= nil and r.dig > 0.02
	if r then
		g.dug.Size = UDim2.fromScale(math.clamp(r.dig, 0, 1), 1)
	end
	local text, colour = "", "#ffffff"
	if now < WORD.till then
		text, colour = WORD.text, WORD.colour
	elseif r and r.hot then
		text, colour = "Brake too hot!", "#ff8a6a"
	elseif want == "hop" and r then
		text, colour = "HOP!", "#ffd35c"
	elseif want == "brake" then
		text, colour = "BRAKE!", "#ff9a6a"
	elseif want == "dig" and r then
		text, colour = if r.v < Track.DIG_SPEED then "Digging..." else "BRAKE to dig the gems!", "#ffa8ec"
	elseif want == "roll" then
		text, colour = "Let go of the brake, the gems are just ahead", "#ffa8ec"
	end
	-- (Under the room's name while that's up: client/PlaceBanner.)
	local y = 118
	local pg = player:FindFirstChild("PlayerGui")
	local title = pg and pg:FindFirstChild("PlaceBanner")
	title = title and title:FindFirstChild("Arrival")
	if title then
		local t, scale = title :: GuiObject, g.root.Parent:FindFirstChildOfClass("UIScale")
		y = math.max(y, math.floor((t.AbsolutePosition.Y + t.AbsoluteSize.Y - g.root.AbsolutePosition.Y) / (if scale then scale.Scale else 1)))
	end
	if g.wordY ~= y then
		g.wordY = y
		g.word.Position = UDim2.new(0.5, 0, 0, y)
	end
	if g.word.Text ~= text then
		Ui.setText(g.word, text)
		g.word.TextColor3 = Color3.fromHex(colour)
	end
end

-- The wheels on the rails, round and round (tools/audio/synth.mjs cart-roll-loop).
local function rolling(): Sound?
	local sp, part = Sfx.find("cart-roll-loop")
	local s = if sp and part and sp.id ~= 0 then Mixer.sound(sp.id, Mixer.town, "CartRoll") else nil
	if s then
		Mixer.region(s, part.start, part.length, true)
		s.Volume = 0
		pcall(s.Play, s)
	end
	return s
end

function Cart.step(dt: number)
	local c = on
	if not c then
		return
	end
	dt = math.min(dt, 0.1)
	local o = c.o
	local _, root, humanoid = SandKit.body()
	if not root or not humanoid then
		o.leave()
		return
	end
	c.t += dt
	local r = o.ride
	local u, y, v, yaw, climb, h
	local happened: { { string } } = {}
	if o.pose then
		local input: Input = { side = c.side, brake = c.brake, hop = os.clock() - c.hopAt < 0.15 }
		if input.hop then
			c.hopAt = -1
		end
		u, y, v, yaw, climb, h = o.pose(dt, input)
		if on ~= c then
			return -- (that was the end of the ride)
		end
	else
		if o.follow then
			o.follow(dt)
		else
			-- (In short steps, so nothing's jumped over when a phone drops frames.)
			local left = dt
			while left > 1e-4 and r.mode ~= "stop" do
				local d = math.min(left, 1 / 60)
				left -= d
				local hop = os.clock() - c.hopAt < 0.15 and r.h <= 0
				if hop then
					c.hopAt = -1
				end
				for _, e in Track.step(r, { side = c.side, brake = c.brake, hop = hop }, d) do
					table.insert(happened, e)
				end
				c.side = nil
			end
		end
		local e = r.g.edges[r.edge]
		u, y, v, yaw, climb = Track.on(e, r.s, r.pick)
		h = r.h
	end
	c.side = nil
	local speed = if r then r.v else (Vector3.new(u, y, v) - c.o.frame:PointToObjectSpace(c.at.Position)).Magnitude / math.max(dt, 1e-3)
	-- Leaning into a bend, and the rattle of old rails.
	local turn = (yaw - c.last + math.pi) % (math.pi * 2) - math.pi
	c.last = yaw
	c.lean += (math.clamp(turn / math.max(dt, 1e-3) * 0.05, -0.12, 0.12) - c.lean) * ease(6, dt)
	local rattle = if Motion.reduced() then 0 else math.clamp(speed / 40, 0, 1)
	local at = o.frame
		* CFrame.new(u, y + 0.97 + h + math.abs(math.sin(c.t * 21)) * 0.05 * rattle, v)
		* CFrame.Angles(0, yaw, 0)
		* CFrame.Angles(climb, 0, c.lean + math.sin(c.t * 17) * 0.006 * rattle)
	c.at = at
	-- The cart and the canary: bobbing and glowing when she sings.
	SandKit.shift(c.cart, at)
	if c.cage[1] then
		local K = Kit.CAGE_AT
		local swing = CFrame.Angles(math.sin(c.t * 3.1) * 0.05 * rattle, 0, -c.lean * 0.9)
		local cage = at * CFrame.new(K[1], K[2], K[3]) * swing
		SandKit.shift(c.cage, cage)
		local song = if o.sings then o.sings() elseif r then Track.sings(r) else nil
		local bob = if song then math.abs(math.sin(c.t * 9)) * 0.16 else 0
		SandKit.shift(c.bird, cage * CFrame.new(0, bob, 0) * CFrame.Angles(if song == false then 0.35 else 0, 0, 0))
		if c.glow then
			c.glow.Brightness += ((if song then 2.4 else 0) - c.glow.Brightness) * ease(8, dt)
		end
		c.sang -= dt
		if song and c.sang <= 0 then
			c.sang = 1.5
			SandKit.play("canary-song", 0.96 + math.random() * 0.1, 0.3)
		elseif song == nil then
			c.sang = math.min(c.sang, 0.2)
		end
	end
	local car = c.car
	if car then
		-- (Its model's nose is +Z, the way's -Z.)
		car:PivotTo(at * CFrame.new(0, -0.35, 0) * CFrame.Angles(0, math.pi, 0))
	end
	humanoid.PlatformStand = true
	root.CFrame = if car then at * CFrame.new(0, 1.6, 0) else Cart.stand(at, o.seat or 1, root, humanoid)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	-- The wheels' rumble, by how fast they turn.
	if not c.roll and not c.rolled then
		c.rolled = true
		c.roll = rolling()
	end
	local roll = c.roll
	if roll then
		local quiet = not Mixer.settings().town.on or Mixer.muted() or Mixer.held()
		local loud = if quiet or h > 0.05 then 0 else math.clamp(speed / 44, 0, 1) * 0.2
		roll.Volume += (loud - roll.Volume) * ease(9, dt)
		roll.PlaybackSpeed = 0.75 + math.clamp(speed / 60, 0, 1) * 0.45
	end
	-- The camera.
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
		local fov = 70
		if o.view then
			local cf, f = o.view(at)
			cam.CFrame = cf
			fov = f or 70
		else
			if c.first then
				c.yaw = yaw
			end
			c.yaw += ((yaw - c.yaw + math.pi) % (math.pi * 2) - math.pi) * ease(5.5, dt)
			local base = o.frame * CFrame.new(u, y + 0.97 + h * 0.4, v) * CFrame.Angles(0, c.yaw, 0) * CFrame.Angles(climb * 0.7, 0, 0)
			cam.CFrame = CFrame.lookAt((base * CFrame.new(0, 13.5, 19)).Position, (base * CFrame.new(0, 2.5, -24)).Position)
			fov = 70 + (if Motion.reduced() then 0 else math.clamp((speed - 30) / 40, 0, 1) * 9)
		end
		c.shake = math.max(0, c.shake - dt * 1.8)
		if c.shake > 0 then
			local k = c.shake * c.shake * 0.5
			cam.CFrame *= CFrame.new(math.noise(c.t * 14, 1) * k * 2, math.noise(c.t * 14, 5) * k * 2, 0)
		end
		if o.view == nil then
			clearView(c, cam.CFrame.Position, (at * CFrame.new(0, 3.5, 0)).Position, dt)
		end
		cam.FieldOfView += (fov - cam.FieldOfView) * (if c.first then 1 else ease(4, dt))
	end
	c.first = false
	if GuiService.TouchControlsEnabled then
		GuiService.TouchControlsEnabled = false
	end
	paint(c, r, dt)
	for _, e in happened do
		if on ~= c then
			break
		end
		o.event(e[1], e[2])
	end
end

return Cart
