--!strict
-- Flying, Minecraft creative style (Kegan, 2026-12-18), for whoever the server lets fly: its
-- admins, and players an admin turned flight on for in the admin panel (server/Admin "flight" sets
-- the player's CanFly attribute; it ends when they leave). Double-tap jump on foot to take off or
-- drop, jump (Space) climbs, Shift sinks, WASD moves flat whichever way the camera looks, Ctrl
-- flies twice as fast, and letting go stops you dead (no drift). Sinking onto the ground lands
-- you. While flying a chip in the HUD's left column (under STORE, or the admin button) picks the
-- speed (- / +); on a phone it has hold-to-climb and hold-to-sink buttons too.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local TownCamera = require(script.Parent.TownCamera) :: any
local GetIn = require(script.Parent.GetIn) :: any

local Flight = {}

local player = Players.LocalPlayer
local flying = false
local flyForce: LinearVelocity? = nil
local flyAlign: AlignOrientation? = nil
local flyVel = Vector3.zero
local FLY_BASE = 40 -- studs a second at x1 (a 5-stud avatar: about Minecraft's fly speed, scaled)
local FLY_SPEEDS = { 0.5, 1, 2, 4, 8, 16 }
local flySpeed = 2 -- an index into FLY_SPEEDS
local holdUp, holdDown = false, false -- the phone chip's buttons
local lastJump = 0 -- the last JumpRequest (it repeats every frame while jump is held)
local pressAt = 0 -- when the last separate jump press began
local flyChanged: () -> () = function() end
local menuCovered = false -- a menu or pop-up covers the screen (place, below)

-- The server decides who may fly: admins, and players an admin turned flight on for (Admin "flight").
local function allowed(): boolean
	return player:GetAttribute("CanFly") == true
end

local function rootPart(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function stopFly()
	flying = false
	holdUp, holdDown = false, false
	if flyForce then
		local att = flyForce.Attachment0
		flyForce:Destroy()
		if att then
			att:Destroy()
		end
	end
	if flyAlign then
		flyAlign:Destroy()
	end
	flyForce, flyAlign = nil, nil
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if h then
		h.PlatformStand = false
		h:ChangeState(Enum.HumanoidStateType.Freefall)
	end
	flyChanged()
end

local function startFly(): boolean
	local root = rootPart()
	if not root or not allowed() then
		return false
	end
	stopFly()
	flying = true
	flyVel = Vector3.zero
	local att = Instance.new("Attachment")
	att.Name = "AdminFly"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = math.huge
	lv.VectorVelocity = Vector3.zero
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.Parent = root
	local ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.MaxTorque = math.huge
	ao.Responsiveness = 30
	ao.Parent = root
	flyForce, flyAlign = lv, ao
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if h then
		h.PlatformStand = true
	end
	flyChanged()
	return true
end

-- Only on foot: in a car, Space is the drift.
local function canFly(): boolean
	return allowed() and TownCamera.isWalking() and GetIn.riding() == nil and rootPart() ~= nil
end

-- A separate jump press is a JumpRequest after a gap (held jump repeats every frame). Two presses
-- within 0.3 s toggle flying, as in Minecraft.
UserInputService.JumpRequest:Connect(function()
	local t = os.clock()
	local fresh = t - lastJump > 0.1
	lastJump = t
	if not fresh then
		return
	end
	if t - pressAt < 0.3 then
		pressAt = 0
		if flying then
			stopFly()
		elseif canFly() then
			startFly()
		end
	else
		pressAt = t
	end
end)

local function keyDown(...: Enum.KeyCode): boolean
	for _, k in { ... } do
		if UserInputService:IsKeyDown(k) then
			return true
		end
	end
	return false
end

local function ground(root: BasePart, h: Humanoid?): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: any }
	local reach = root.Size.Y / 2 + (if h then h.HipHeight else 2) + 0.4
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), params)
	return hit ~= nil and hit.Instance.CanCollide
end

RunService.RenderStepped:Connect(function(dt: number)
	local lv, ao = flyForce, flyAlign
	if not (flying and lv and ao) then
		return
	end
	local root = rootPart()
	if not root or GetIn.riding() ~= nil or not allowed() then
		stopFly()
		return
	end
	local look = workspace.CurrentCamera.CFrame.LookVector
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	-- WASD (or the thumbstick) moves flat, the way the camera faces; MoveDirection already is.
	local move = if h then Vector3.new(h.MoveDirection.X, 0, h.MoveDirection.Z) else Vector3.zero
	if move.Magnitude > 1 then
		move = move.Unit
	end
	local typing = UserInputService:GetFocusedTextBox() ~= nil
	local up = holdUp or (not typing and keyDown(Enum.KeyCode.Space, Enum.KeyCode.ButtonA)) or os.clock() - lastJump < 0.12
	local down = holdDown or (not typing and keyDown(Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonB))
	local y = (if up then 1 else 0) - (if down then 1 else 0)
	local fast = if not typing and keyDown(Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl, Enum.KeyCode.ButtonL3) then 2 else 1
	local speed = FLY_BASE * FLY_SPEEDS[flySpeed] * fast
	local want = Vector3.new(move.X * speed, y * speed * 0.75, move.Z * speed)
	-- A quick ease in and out (a tenth of a second), so it starts and stops crisply but never jerks.
	flyVel = flyVel:Lerp(want, 1 - math.exp(-dt * 22))
	if want.Magnitude == 0 and flyVel.Magnitude < 0.5 then
		flyVel = Vector3.zero
	end
	lv.VectorVelocity = flyVel
	ao.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(look.X, 0, look.Z) + Vector3.new(0, 0, 1e-4))
	-- Sinking onto solid ground lands you.
	if down and not up and ground(root, h) then
		stopFly()
	end
end)
player.CharacterAdded:Connect(function()
	flying = false
	flyForce, flyAlign = nil, nil
	flyChanged()
end)

-- The fly chip while flying: the speed with - and +, and on a phone hold-to-climb and hold-to-sink
-- buttons. It sits in the HUD's left column, under STORE (or the admin button), where no card goes:
-- at the bottom centre it covered the town card when visiting (Kegan, 2026-12-18).
local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local CHIP_W = if touch then 336 else 224
local flyChip, chipFace = Ui.shadowed({
	Name = "AdminFly",
	Visible = false,
	Size = UDim2.fromOffset(CHIP_W, 56),
	ZIndex = 5,
}, { radius = 14, stroke = 2.5, drop = 3, colors = "navy" })
flyChip:SetAttribute("NoMotion", true)
Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = chipFace })
local function chipButton(order: number, text: string, colors: string, onClick: (() -> ())?): TextButton
	local shadow, face = Ui.button({ Size = UDim2.fromOffset(40, 40), LayoutOrder = order, ZIndex = 6, Parent = chipFace }, colors, onClick, { radius = 10, stroke = 2, drop = 2, text = text, textSize = 26 })
	shadow:SetAttribute("NoMotion", true)
	return face
end
local function hold(face: TextButton, set: (boolean) -> ())
	face.InputBegan:Connect(function(i: InputObject)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			set(true)
		end
	end)
	face.InputEnded:Connect(function(i: InputObject)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			set(false)
		end
	end)
end
if touch then
	hold(chipButton(1, "▼", "garage"), function(on: boolean)
		holdDown = on
	end)
end
chipButton(2, "-", "broke", function()
	flySpeed = math.max(1, flySpeed - 1)
	flyChanged()
end)
local speedText = Ui.text({ Name = "Speed", Text = "", TextSize = 22, Size = UDim2.fromOffset(110, 40), LayoutOrder = 3, ZIndex = 6, Stroke = 2, Parent = chipFace })
chipButton(4, "+", "green", function()
	flySpeed = math.min(#FLY_SPEEDS, flySpeed + 1)
	flyChanged()
end)
if touch then
	hold(chipButton(5, "▲", "garage"), function(on: boolean)
		holdUp = on
	end)
end
local function speedName(i: number): string
	local v = FLY_SPEEDS[i]
	return `FLY ×{v}`
end
flyChanged = function()
	flyChip.Visible = flying and not menuCovered
	speedText.Text = speedName(flySpeed)
end
flyChanged()
-- ---------- Where the chip goes, and when it hides ----------

-- Whether a menu or pop-up covers the HUD: something big you can see or tap (a dimmed backdrop, a
-- tap-away button). Empty full-screen layers don't count: the reward fly-to-HUD layer
-- (Popups/Fly) stays in the HUD after the first reward (it hid the admin button for good).
function Flight.menuOpen(root: GuiObject): boolean
	local screen = root.AbsoluteSize
	local function covers(c: Instance, depth: number): boolean
		if not (c:IsA("GuiObject") and c.Visible and c.AbsoluteSize.X >= screen.X * 0.6 and c.AbsoluteSize.Y >= screen.Y * 0.6) then
			return false
		end
		if c:IsA("GuiButton") or c.BackgroundTransparency < 1 then
			return true
		end
		if depth > 0 then
			for _, k in c:GetChildren() do
				if covers(k, depth - 1) then
					return true
				end
			end
		end
		return false
	end
	for _, c in root:GetChildren() do
		if covers(c, 2) then
			return true
		end
	end
	return false
end

local function place()
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	local left = root and root:FindFirstChild("Left")
	if not (root and root:IsA("GuiObject") and left) then
		return
	end
	if flyChip.Parent ~= left then
		flyChip.Parent = left
	end
	-- Left edge on the STORE tile's (RobuxStore is 84 wide, its 72 tile 6 in); under the admin
	-- button when there is one, else under STORE's label, else under the counters.
	local function bottom(name: string): number?
		local g = left:FindFirstChild(name)
		if g and g:IsA("GuiObject") and g.Visible then
			return g.Position.Y.Offset + g.Size.Y.Offset * (1 - g.AnchorPoint.Y)
		end
		return nil
	end
	local store = left:FindFirstChild("RobuxStore")
	local x = if store and store:IsA("GuiObject") then store.Position.X.Offset + 6 else 10
	local y = bottom("AdminButton") or bottom("RobuxStore") or bottom("HubEventPill") or bottom("Pills") or 134
	flyChip.Position = UDim2.fromOffset(x, y + 12)
	-- Out of the way of menus, and of the admin panel while it's open.
	local admin = pg and pg:FindFirstChild("CartopiaAdmin")
	menuCovered = Flight.menuOpen(root) or (admin ~= nil and admin:FindFirstChild("Panel", true) ~= nil)
	flyChip.Visible = flying and not menuCovered
end

local function toast(text: string)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local list = hud and hud:FindFirstChild("Root") and hud.Root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(5, function()
		Motion.out(t)
	end)
end

-- ---------- What the admin panel uses ----------

Flight.SPEEDS = FLY_SPEEDS
function Flight.flying(): boolean
	return flying
end
function Flight.start(): boolean
	return startFly()
end
function Flight.stop()
	if flying then
		stopFly()
	end
end
function Flight.speed(): number
	return flySpeed
end
function Flight.setSpeed(i: number)
	flySpeed = math.clamp(i, 1, #FLY_SPEEDS)
	flyChanged()
end

local started = false
function Flight.run()
	if started then
		return
	end
	started = true
	-- Told when an admin turns flight on or off for you (not for admins, who always have it).
	local was = allowed()
	player:GetAttributeChangedSignal("CanFly"):Connect(function()
		local now = allowed()
		if now and not was then
			toast("🕊️ You can fly! Double-tap jump to take off, Space up, Shift down.")
		elseif was and not now then
			if flying then
				stopFly()
			end
			toast("🕊️ Flying is off.")
		end
		was = now
	end)
	task.spawn(function()
		while true do
			pcall(place)
			task.wait(0.2)
		end
	end)
end

return Flight
