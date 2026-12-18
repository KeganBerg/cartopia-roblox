--!strict
-- The admin panel's screen (server/Admin). The server only puts this script in an admin's own
-- PlayerGui, with the AdminRemote beside it, so nobody else's game has it. Everything that
-- changes a town goes through the remote, where the server checks it again; the time, season and
-- weather here change only this player's own view, and fly, noclip and speed only their avatar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")

local holder = script.Parent :: ScreenGui
local remote = holder:WaitForChild("AdminRemote") :: RemoteFunction
local player = Players.LocalPlayer
-- The game's own client modules (outside a running game, in the emulator, they stay in StarterPlayer).
local scripts = if RunService:IsRunning() then player:WaitForChild("PlayerScripts") else game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local Client = scripts:WaitForChild("Client")
local Ui = require(Client:WaitForChild("Ui")) :: any
local ClockShift = require(Client:WaitForChild("ClockShift")) :: any
local TownWeather = require(Client:WaitForChild("TownWeather")) :: any
local TownCamera = require(Client:WaitForChild("TownCamera")) :: any
local GetIn = require(Client:WaitForChild("GetIn")) :: any
local Visitors = require(Client:WaitForChild("Visitors")) :: any
local SeasonLook = require(Client:WaitForChild("SeasonLook")) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local clock = require(Game:WaitForChild("clock")) :: any
local weather = require(Game:WaitForChild("weather")) :: any
local season = require(Game:WaitForChild("scene_season")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any

local realSeason = { scene = season.SEASON, catalog = Catalog.SEASON }

-- ---------- Talking to the server ----------
local info: any = { players = {}, cars = {}, plots = 0, server = {} }
local target = player.UserId -- whose town the buttons change

local toastLabel: TextLabel? = nil
local function say(text: string)
	local l = toastLabel
	if not l then
		return
	end
	l.Text = text
	l.Visible = true
	local mine = text
	task.delay(3, function()
		if l.Text == mine then
			l.Visible = false
		end
	end)
end

local WHY = {
	["not allowed"] = "Only the game's owner can do that.",
	["not here"] = "That player isn't in this server.",
	["town not loaded"] = "Their town hasn't loaded yet.",
	["slow down"] = "Slow down a little.",
	["bad amount"] = "That amount won't work.",
	["no such car"] = "No car by that name.",
	["nowhere"] = "Can't go there.",
	["empty"] = "Write the banner's message first.",
	["bad weather"] = "Pick a weather.",
	["bad season"] = "Pick a season.",
	["not allowed words"] = "Roblox's filter won't let that message be shown.",
	["bad code"] = "Codes are 1 to 20 letters or numbers.",
	["bad reward"] = "Give the reward at least one amount (within the limits).",
	["bad days"] = "Days run from 1 to 365 (or blank for no end).",
	["bad likes"] = "Type a number of likes.",
	["too many"] = "That's the most there can be. Remove one first.",
	["no such code"] = "No code by that name.",
	["no such goal"] = "No goal at that many likes.",
	["store down"] = "Roblox's data store didn't answer. Try again.",
}
local function call(op: string, ...: any): (boolean, any)
	local sent, ok, result = pcall(remote.InvokeServer, remote, op, ...)
	if not sent then
		say("Couldn't reach the server.")
		return false, nil
	end
	if not ok then
		say(WHY[result] or `Didn't work ({tostring(result)})`)
	end
	return ok, result
end

local function refresh()
	local ok, result = call("info")
	if ok and type(result) == "table" then
		info = result
	end
end

local function targetCard(): any
	for _, p in info.players do
		if p.userId == target then
			return p
		end
	end
	return nil
end

-- ---------- Fly, noclip and speed (this player's own avatar) ----------
-- Flying works like Minecraft's creative mode (Kegan, 2026-12-18): double-tap jump on foot to take
-- off or drop, jump (Space) climbs, Shift sinks, WASD moves flat whichever way the camera looks,
-- Ctrl flies twice as fast, and letting go stops you dead (no drift). Sinking onto the ground
-- lands you. The fly speed is picked on the chip at the bottom while flying (- / +), or in the
-- panel's Move page; on a phone the chip has hold-to-climb and hold-to-sink buttons too.
local flying = false
local noclip = false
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
local menuCovered = false -- a menu or pop-up covers the screen (placeToggle, below)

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

local function startFly()
	local root = rootPart()
	if not root then
		say("Walk around first (press the walk button), then fly.")
		return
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
end

-- Only on foot: in a car, Space is the drift.
local function canFly(): boolean
	return TownCamera.isWalking() and GetIn.riding() == nil and rootPart() ~= nil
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
	if not root or GetIn.riding() ~= nil then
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
RunService.Stepped:Connect(function()
	if noclip and player.Character then
		for _, d in player.Character:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
			end
		end
	end
end)
player.CharacterAdded:Connect(function()
	flying = false
	flyForce, flyAlign = nil, nil
	flyChanged()
end)

-- The fly chip while flying: the speed with - and +, and on a phone hold-to-climb and hold-to-sink
-- buttons. It sits in the HUD's left column under the admin button (placeToggle), where no card
-- goes: at the bottom centre it covered the town card when visiting (Kegan, 2026-12-18).
local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local CHIP_W = if touch then 336 else 224
local flyChip, chipFace = Ui.shadowed({
	Name = "AdminFly",
	Visible = false,
	Size = UDim2.fromOffset(CHIP_W, 56),
	ZIndex = 5,
	Parent = holder,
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

-- ---------- The debug readout (top right) ----------
local debugOn = false
local debugLabel: TextLabel = Ui.text({
	Name = "AdminDebug",
	Body = true,
	Visible = false,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 60),
	Size = UDim2.fromOffset(230, 150),
	BackgroundTransparency = 0.35,
	BackgroundColor3 = Color3.fromHex("#0a1630"),
	Parent = holder,
})
Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 6), Parent = debugLabel })
Ui.corner(8).Parent = debugLabel

local frames, frameAt, fps = 0, os.clock(), 0
RunService.RenderStepped:Connect(function()
	frames += 1
	local t = os.clock()
	if t - frameAt >= 0.5 then
		fps = math.floor(frames / (t - frameAt) + 0.5)
		frames, frameAt = 0, t
	end
end)
-- The readout, once a second while it's on (the server's numbers come with the player list).
local function drawDebug()
	refresh()
	local s = info.server or {}
	local root = rootPart()
	local pos = if root then root.Position else Vector3.zero
	local ping = math.floor(player:GetNetworkPing() * 1000)
	debugLabel.Text = table.concat({
		`FPS {fps}   ping {ping} ms`,
		`Your memory {math.floor(Stats:GetTotalMemoryUsageMb())} MB`,
		`Server memory {s.memoryMb or "?"} MB`,
		`Server physics {s.physicsFps or "?"} fps, beat {s.heartbeatMs or "?"} ms`,
		`Players {s.players or "?"}   up {math.floor((s.uptime or 0) / 60)} min`,
		`Parts here {s.instances or "?"}   version {s.version or "?"}`,
		`At {math.floor(pos.X)}, {math.floor(pos.Y)}, {math.floor(pos.Z)}`,
		`Town hour {math.floor(clock.townHour(ClockShift.now()))}   {season.SEASON}`,
	}, "\n")
end
task.spawn(function()
	while true do
		task.wait(1)
		if debugOn then
			pcall(drawDebug)
		end
	end
end)

-- ---------- Small building blocks ----------
local ROW = 40
-- Items in a row go left to right in the order they're made.
local made = 0
local function nextOrder(order: number?): number
	made += 1
	return order or made
end

local function row(parent: Instance, order: number, height: number?): Frame
	return Ui.new("Frame", {
		Name = `Row{order}`,
		LayoutOrder = order,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -8, 0, height or ROW),
		Parent = parent,
	}, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
end

local function label(parent: Instance, text: string, width: number, order: number?): TextLabel
	return Ui.text({ Text = text, TextSize = 16, Body = true, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(width, ROW), LayoutOrder = nextOrder(order), TextTruncate = Enum.TextTruncate.AtEnd, Parent = parent })
end

local function heading(parent: Instance, text: string, order: number)
	local r = row(parent, order, 28)
	Ui.text({ Text = text, TextSize = 18, TextColor3 = Ui.BLUE, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 1, 0), Parent = r })
end

local function button(parent: Instance, text: string, width: number, kind: string?, onClick: () -> (), order: number?): Frame
	local b = Ui.buy({ Size = UDim2.fromOffset(width, 34), LayoutOrder = nextOrder(order), Parent = parent }, text, kind or "green", onClick, 14)
	return b
end

-- A button that asks to be pressed again before it does anything that can't be undone.
local function careful(parent: Instance, text: string, width: number, onClick: () -> (), order: number?)
	local armed = false
	local frame: Frame
	frame = button(parent, text, width, "broke", function()
		local face = (frame :: any).Face
		local l = face and face:FindFirstChild("Label") :: TextLabel?
		if not armed then
			armed = true
			if l then
				Ui.setText(l, "Sure? Tap again")
			end
			task.delay(3, function()
				armed = false
				-- (The page may have been redrawn or closed since.)
				if l and l.Parent and l:IsDescendantOf(game) then
					Ui.setText(l, text)
				end
			end)
			return
		end
		armed = false
		if l then
			Ui.setText(l, text)
		end
		onClick()
	end, order)
end

local function box(parent: Instance, placeholder: string, width: number, order: number?): TextBox
	return Ui.new("TextBox", {
		PlaceholderText = placeholder,
		Text = "",
		ClearTextOnFocus = false,
		FontFace = Ui.BODY,
		TextSize = 16,
		TextColor3 = Ui.INK,
		BackgroundColor3 = Ui.WHITE,
		Size = UDim2.fromOffset(width, 34),
		LayoutOrder = nextOrder(order),
		Parent = parent,
	}, { Ui.corner(8), Ui.stroke(2, Ui.EDGE) })
end

-- "1m", "250k", "1,500" -> a number.
local function amount(text: string): number?
	local t = string.lower(string.gsub(text, "[,%s]", ""))
	local n, unit = string.match(t, "^(%-?[%d%.]+)([kmb]?)$")
	local v = tonumber(n)
	if not v then
		return nil
	end
	local scale = ({ k = 1e3, m = 1e6, b = 1e9 } :: any)[unit] or 1
	return math.floor(v * scale + 0.5)
end

-- ---------- The pages ----------
local PAGES = {
	{ id = "money", label = "Money" },
	{ id = "items", label = "Cars" },
	{ id = "world", label = "World" },
	{ id = "move", label = "Move" },
	{ id = "people", label = "Players" },
	{ id = "live", label = "Live" },
	{ id = "codes", label = "Codes" },
}

local FIELDS = {
	{ "coins", "Coins" },
	{ "bucks", "Gems" },
	{ "parts", "Parts" },
	{ "xp", "XP" },
	{ "level", "Level" },
}

local function pageMoney(list: Instance, redraw: () -> ())
	local card = targetCard() or {}
	heading(list, "Their money and level", 1)
	for i, f in FIELDS do
		local field, name = f[1], f[2]
		local r = row(list, 1 + i)
		label(r, `{name}: {Ui.commas(card[field] or 0)}`, 150)
		local input = box(r, "amount", 110)
		button(r, "Give", 70, "green", function()
			local v = amount(input.Text)
			if v and call("give", target, field, v) then
				say(`Gave {Ui.commas(v)} {name}`)
				refresh()
				redraw()
			end
		end)
		button(r, "Set", 60, "garage", function()
			local v = amount(input.Text)
			if v and call("set", target, field, v) then
				say(`{name} set to {Ui.commas(v)}`)
				refresh()
				redraw()
			end
		end)
	end
	heading(list, "Quick", 10)
	local quick = {
		{ "+1M coins", "coins", 1e6 },
		{ "+10K gems", "bucks", 1e4 },
		{ "+1K parts", "parts", 1e3 },
		{ "+1 level", "level", 1 },
	}
	local r = row(list, 11)
	for _, q in quick do
		button(r, q[1] :: string, 112, "garage", function()
			if call("give", target, q[2], q[3]) then
				say(`{q[1]} done`)
				refresh()
				redraw()
			end
		end)
	end
end

local carFilter = ""
local function pageItems(list: Instance, redraw: () -> ())
	heading(list, "Free crates", 1)
	local r = row(list, 2)
	button(r, "+1 Gold Crate", 140, "garage", function()
		if call("crate", target, 1) then
			say("A free Gold Crate is waiting in the Crate Depot")
		end
	end)
	button(r, "+10 Gold Crates", 150, "garage", function()
		if call("crate", target, 10) then
			say("10 free Gold Crates are waiting in the Crate Depot")
		end
	end)
	heading(list, "Give a car (tap one)", 3)
	local s = row(list, 4)
	local search = box(s, "search cars", 300)
	search.Text = carFilter
	search.FocusLost:Connect(function()
		carFilter = search.Text
		redraw()
	end)
	local n = 0
	for _, c in info.cars do
		local name = string.lower(c.name .. " " .. c.id)
		if carFilter == "" or string.find(name, string.lower(carFilter), 1, true) then
			n += 1
			local line = row(list, 10 + n, 36)
			label(line, `{c.name}  (level {c.level})`, 300)
			button(line, "Give", 80, "green", function()
				if call("car", target, c.id) then
					say(`{c.name} is in their garage`)
				end
			end)
		end
	end
end

local function setSeason(name: string?)
	season.SEASON = name or realSeason.scene
	Catalog.SEASON = name or realSeason.catalog
	SeasonLook.set(name)
end

local function pageWorld(list: Instance, _redraw: () -> ())
	heading(list, "Time of day (your view only)", 1)
	local hours = { { "6am", 6 }, { "9am", 9 }, { "Noon", 12 }, { "4pm", 16 }, { "7pm", 19 }, { "10pm", 22 }, { "2am", 2 } }
	local r1 = row(list, 2)
	local r2 = row(list, 3)
	for i, h in hours do
		button(if i <= 4 then r1 else r2, h[1] :: string, 90, "garage", function()
			local phase = (((h[2] :: number) - 12) / 24) % 1
			ClockShift.frozen = clock.nextPhaseAt(phase, DateTime.now().UnixTimestampMillis)
			say(`Time stopped at {h[1]}`)
		end)
	end
	button(r2, "Real time", 100, "green", function()
		ClockShift.frozen = nil
		say("Back to the real time")
	end)

	heading(list, "Season (your view only)", 4)
	local r3 = row(list, 5)
	for _, s in { "winter", "spring", "summer", "fall" } do
		button(r3, s:sub(1, 1):upper() .. s:sub(2), 84, "garage", function()
			setSeason(s)
			say(`Season: {s}. The lawn and greenery change; snow on trees and bare winter branches need a model rebuild.`)
		end)
	end
	button(r3, "Real", 64, "green", function()
		setSeason(nil)
		say("Back to the real season")
	end)

	heading(list, "Weather (your view only)", 6)
	local kinds = weather.WEATHER_KINDS
	local rowAt, inRow = 7, 0
	local r = row(list, rowAt)
	for _, k in kinds do
		if inRow == 4 then
			rowAt += 1
			r = row(list, rowAt)
			inRow = 0
		end
		inRow += 1
		button(r, k, 104, "garage", function()
			local ok = pcall(TownWeather.pin, k)
			say(if ok then `Weather: {k}` else `Can't show {k}`)
		end)
	end
	local rr = row(list, rowAt + 1)
	button(rr, "Real weather", 140, "green", function()
		TownWeather.pin(nil)
		say("Back to the real weather")
	end)

	heading(list, "Events", 30)
	local e = row(list, 31)
	button(e, "Visitor now", 130, "garage", function()
		if call("visitor", target) then
			if target == player.UserId then
				task.delay(0.3, Visitors.ask)
			end
			say("A visitor is on the way")
		end
	end)
	button(e, "Rave for everyone", 170, "broke", function()
		if call("rave") then
			say("Rave Mode is on in every server")
		end
	end)
end

local SPEEDS = { 1, 2, 4, 8 }
local function pageMove(list: Instance, redraw: () -> ())
	heading(list, "Your avatar", 1)
	local r = row(list, 2)
	button(r, if flying then "Fly: ON" else "Fly: off", 110, if flying then "green" else "grey", function()
		if flying then
			stopFly()
		else
			if not TownCamera.isWalking() then
				TownCamera.setWalking(true)
				task.wait(0.2)
			end
			startFly()
		end
		redraw()
	end)
	button(r, if noclip then "Noclip: ON" else "Noclip: off", 130, if noclip then "green" else "grey", function()
		noclip = not noclip
		if not noclip and player.Character then
			-- Back to normal: Roblox puts the body's collisions back on respawn; the torso and root
			-- are the ones that matter for walking.
			for _, d in player.Character:GetDescendants() do
				if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
					d.CanCollide = d.Name == "UpperTorso" or d.Name == "LowerTorso" or d.Name == "Torso" or d.Name == "Head"
				end
			end
		end
		redraw()
	end)
	local s = row(list, 3)
	label(s, "Walk", 60)
	for _, v in SPEEDS do
		button(s, `x{v}`, 60, if GetIn.speedScale == v then "green" else "grey", function()
			GetIn.speedScale = v
			pcall(GetIn.applySpeed)
			redraw()
		end)
	end
	-- The fly speed and how to fly, one block (row 4) so the rows below keep their order.
	local block = row(list, 4, ROW + 42)
	local blockList = block:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	blockList.FillDirection = Enum.FillDirection.Vertical
	local f = row(block, 1)
	label(f, "Fly", 60)
	for i, v in FLY_SPEEDS do
		button(f, `x{v}`, 52, if flySpeed == i then "green" else "grey", function()
			flySpeed = i
			flyChanged()
			redraw()
		end)
	end
	local tip = row(block, 2, 36)
	Ui.text({ Text = "Double-tap jump to fly or drop. Space up, Shift down, Ctrl faster.", Body = true, TextSize = 14, TextColor3 = Ui.MUTED, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 1, 0), Parent = tip })

	heading(list, "Teleport the chosen player", 5)
	local t = row(list, 6)
	local function went(ok: boolean)
		if ok and target == player.UserId then
			TownCamera.setWalking(true)
		end
	end
	button(t, "Hub", 70, "garage", function()
		went(call("tp", target, "hub"))
	end)
	local plot = box(t, `plot 0-{math.max(0, (info.plots or 1) - 1)}`, 110)
	button(t, "Go to plot", 110, "garage", function()
		local i = tonumber(plot.Text)
		if i then
			went(call("tp", target, "plot", math.floor(i)))
		end
	end)
	heading(list, "Go to a player", 7)
	for i, p in info.players do
		if p.userId ~= target then
			local line = row(list, 10 + i, 36)
			label(line, `{p.display} (@{p.name})`, 250)
			button(line, "Go there", 100, "garage", function()
				went(call("tp", target, "player", p.userId))
			end)
			button(line, "Bring", 80, "garage", function()
				call("tp", p.userId, "player", target)
			end)
		end
	end
end

local inspected: any = nil
local function pagePeople(list: Instance, redraw: () -> ())
	local card = targetCard() or {}
	heading(list, `{card.display or "?"} (@{card.name or "?"})`, 1)
	local r = row(list, 2)
	button(r, "Look at their save", 170, "garage", function()
		local ok, result = call("inspect", target)
		if ok then
			inspected = result
			redraw()
		end
	end)
	if inspected and inspected.card and inspected.card.userId == target then
		local i = inspected
		local lines = {
			`Town "{i.card.town or "?"}"  level {i.card.level}  xp {Ui.commas(i.card.xp or 0)}`,
			`Coins {Ui.commas(i.card.coins or 0)}  gems {Ui.commas(i.card.bucks or 0)}  parts {Ui.commas(i.card.parts or 0)}`,
			`Buildings {i.buildings}  roads {i.roads}  cars {i.cars}`,
			`Trophies {i.trophies or 0}  races won {i.racesWon or 0}  tutorial step {i.tutorial or 0}`,
			`Free crates waiting {i.freeCrates}`,
		}
		for k, text in lines do
			local l = row(list, 2 + k, 24)
			Ui.text({ Text = text, Body = true, TextSize = 14, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 1, 0), Parent = l })
		end
	end
	heading(list, "Careful: these can't be undone", 20)
	local d = row(list, 21)
	careful(d, "Reset their town", 180, function()
		if call("reset", target, "RESET") then
			say("Their town is brand new")
			inspected = nil
			refresh()
			redraw()
		end
	end)
	if target ~= player.UserId then
		careful(d, "Kick them", 130, function()
			if call("kick", target, "Removed by the game's owner.") then
				say("Kicked")
				target = player.UserId
				task.wait(0.5)
				refresh()
				redraw()
			end
		end)
	end
	heading(list, "Debug", 30)
	local g = row(list, 31)
	button(g, if debugOn then "FPS and memory: ON" else "FPS and memory: off", 210, if debugOn then "green" else "grey", function()
		debugOn = not debugOn
		debugLabel.Visible = debugOn
		redraw()
	end)
end


-- ---------- Live events: for every player in every server (server/LiveEvents), as the web's
-- Admin.tsx LiveTab ----------
local KINDS = {
	{ id = "night", icon = "🌙", label = "Night" },
	{ id = "day", icon = "☀️", label = "Day" },
	{ id = "rave", icon = "🎧", label = "Rave" },
	{ id = "weather", icon = "🌦️", label = "Weather" },
	{ id = "banner", icon = "📢", label = "Banner" },
	{ id = "season", icon = "🍂", label = "Season" },
}
local KIND_ICON: { [string]: string } = {}
for _, k in KINDS do
	KIND_ICON[k.id] = k.icon
end
local SKIES = {
	{ "clear", "☀️" }, { "rain", "🌧️" }, { "storm", "⛈️" }, { "drizzle", "🌦️" }, { "fog", "🌫️" },
	{ "wind", "💨" }, { "snow", "🌨️" }, { "blizzard", "❄️" }, { "mist", "🌁" }, { "heat", "🥵" },
}
local SEASONS = { { "winter", "❄️ Winter" }, { "spring", "🌸 Spring" }, { "summer", "☀️ Summer" }, { "fall", "🍂 Fall" } }
local MINUTES = { 5, 15, 30, 60, 120, 360, 1440 }
local liveKind, liveMins, liveSky, liveSeason, liveMsg = "night", 15, "rain", "winter", ""

-- Admin.tsx clock(): h:mm:ss or m:ss.
local function left(ms: number): string
	local sec = math.max(0, math.ceil(ms / 1000))
	local h, m, ss = sec // 3600, (sec % 3600) // 60, sec % 60
	return if h > 0 then string.format("%d:%02d:%02d", h, m, ss) else string.format("%d:%02d", m, ss)
end

local function pageLive(list: Instance, redraw: () -> ())
	local ok, got = call("live")
	local events = if ok and type(got) == "table" and type(got.list) == "table" then got.list else {}
	-- The server's clock to this device's.
	local skew = if ok and type(got) == "table" and type(got.now) == "number" then DateTime.now().UnixTimestampMillis - got.now else 0
	local now = DateTime.now().UnixTimestampMillis - skew
	local running = {}
	for _, e in events do
		if e.from <= now and now < e.to then
			table.insert(running, e)
		end
	end
	heading(list, "Running now (every server)", 1)
	local timers: { [TextLabel]: number } = {}
	if #running == 0 then
		label(row(list, 2), "Nothing live right now.", 400)
	end
	for i, e in running do
		local r = row(list, 1 + i)
		local p = if type(e.payload) == "table" then e.payload else {}
		local sky = if type(p.kind) == "string" then ` · {p.kind}` elseif type(p.season) == "string" then ` · {p.season}` else ""
		label(r, `{KIND_ICON[e.kind] or "✨"} {e.kind}{sky}`, 200)
		local t = label(r, "⏱ " .. left(e.to - now), 110)
		timers[t] = e.to
		button(r, "⏹ End", 90, "broke", function()
			local done, n = call("liveEnd", e.kind)
			if done then
				say(`⏹ Ended {n or 0}`)
				redraw()
			end
		end)
	end
	if #running > 1 then
		careful(row(list, 20), "⏹ End all", 140, function()
			local done, n = call("liveEnd", nil)
			if done then
				say(`⏹ Ended {n or 0}`)
				redraw()
			end
		end)
	end
	task.spawn(function()
		while list.Parent do
			task.wait(1)
			local at = DateTime.now().UnixTimestampMillis - skew
			for l, to in timers do
				l.Text = "⏱ " .. left(to - at)
			end
		end
	end)

	heading(list, "Start for everyone", 21)
	local kr = row(list, 22)
	for _, k in KINDS do
		local on = false
		for _, e in running do
			on = on or e.kind == k.id
		end
		button(kr, `{k.icon} {k.label}{if on then " ●" else ""}`, 84, if k.id == liveKind then "green" else "garage", function()
			liveKind = k.id
			redraw()
		end)
	end
	if liveKind == "weather" then
		local w1, w2 = row(list, 23), row(list, 24)
		for i, w in SKIES do
			button(if i <= 5 then w1 else w2, w[2], 52, if w[1] == liveSky then "green" else "garage", function()
				liveSky = w[1]
				redraw()
			end)
		end
	elseif liveKind == "season" then
		local sr = row(list, 23)
		for _, se in SEASONS do
			button(sr, se[2], 110, if se[1] == liveSeason then "green" else "garage", function()
				liveSeason = se[1]
				redraw()
			end)
		end
	end
	local mr = row(list, 25)
	for _, m in MINUTES do
		button(mr, `⏱ {if m < 60 then `{m}m` else `{m // 60}h`}`, 66, if m == liveMins then "green" else "garage", function()
			liveMins = m
			redraw()
		end)
	end
	local br = row(list, 26)
	local needsMsg = liveKind == "banner"
	local msgBox = box(br, if needsMsg then "📢 Message" else "💬 Toast (optional)", 500)
	msgBox.Text = liveMsg
	msgBox:GetPropertyChangedSignal("Text"):Connect(function()
		if #msgBox.Text > 120 then
			msgBox.Text = string.sub(msgBox.Text, 1, 120)
		end
		liveMsg = msgBox.Text
	end)
	local label_ = ""
	for _, k in KINDS do
		if k.id == liveKind then
			label_ = k.label
		end
	end
	local long = if liveMins < 60 then `{liveMins} min` else `{liveMins // 60} h`
	careful(row(list, 27), `▶ Start {label_} · {long}`, 260, function()
		if needsMsg and not liveMsg:match("%S") then
			say("Write the banner's message first.")
			return
		end
		local payload: { [string]: any } = {}
		if liveMsg:match("%S") then
			payload.message = liveMsg
		end
		if liveKind == "weather" then
			payload.kind = liveSky
		elseif liveKind == "season" then
			payload.season = liveSeason
		end
		if call("liveStart", liveKind, liveMins, payload) then
			liveMsg = ""
			say(`{KIND_ICON[liveKind]} Live for {long}`)
			redraw()
		end
	end)
end

-- ---------- Codes and like goals (server/Codes) ----------
local REWARD_FIELDS = { { "coins", "💰 Coins" }, { "bucks", "💎 Gems" }, { "parts", "⚙ Parts" }, { "fuel", "⛽ Fuel" }, { "crates", "🎁 Crates" } }
local codeForm = { code = "", days = "", likes = "", floor = "", reward = {} :: { [string]: string } }

local function fmt(n: number): string
	local t = tostring(math.floor(n))
	while true do
		local next, k = string.gsub(t, "^(%-?%d+)(%d%d%d)", "%1,%2")
		t = next
		if k == 0 then
			return t
		end
	end
end

local function bound(b: TextBox, key: string, into: { [string]: string })
	b.Text = into[key] or ""
	b:GetPropertyChangedSignal("Text"):Connect(function()
		into[key] = b.Text
	end)
end

local function pageCodes(list: Instance, redraw: () -> ())
	local ok, got = call("codes", "list")
	if not ok or type(got) ~= "table" then
		label(row(list, 1), "Couldn't load the codes. Try again in a moment.", 480)
		return
	end
	local now = got.now or DateTime.now().UnixTimestampMillis

	heading(list, `👍 Like goals · {fmt(got.count or 0)} likes now`, 1)
	local note = if got.fetched then `Roblox's count: {fmt(got.likes or 0)}` else "Roblox's count hasn't come in yet"
	if got.likesFloor then
		note ..= ` · your floor: {fmt(got.likesFloor)}`
	end
	label(row(list, 2, 24), note, 500)
	for i, g in got.goals or {} do
		local r = row(list, 2 + i)
		label(r, `{if (got.count or 0) >= g.likes then "✅" else "🔒"} {fmt(g.likes)} → {g.text}`, 380)
		careful(r, "Remove", 90, function()
			if call("codes", "removeGoal", g.likes) then
				say(`Removed the {fmt(g.likes)} likes goal`)
				redraw()
			end
		end)
	end

	heading(list, "Reward (for a new code or goal)", 40)
	local rr = row(list, 41)
	for _, f in REWARD_FIELDS do
		local b = box(rr, f[2], 96)
		bound(b, f[1], codeForm.reward)
	end
	local function reward(): { [string]: number }?
		local out: { [string]: number } = {}
		local any = false
		for _, f in REWARD_FIELDS do
			local t = codeForm.reward[f[1]] or ""
			if t:match("%S") then
				local v = amount(t)
				if not v or v < 0 then
					say(`{f[2]}: that amount won't work.`)
					return nil
				end
				if v > 0 then
					out[f[1]] = v
					any = true
				end
			end
		end
		if not any then
			say("Type at least one amount for the reward.")
			return nil
		end
		return out
	end

	local cr = row(list, 42)
	bound(box(cr, "🎟 Code (e.g. SUMMER)", 200), "code", codeForm :: any)
	bound(box(cr, "Days (blank = no end)", 170), "days", codeForm :: any)
	button(cr, "Save code", 110, "green", function()
		local r = reward()
		if not r then
			return
		end
		local days = if codeForm.days:match("%S") then amount(codeForm.days) else 0
		if days == nil then
			say("Days run from 1 to 365 (or blank for no end).")
			return
		end
		if call("codes", "set", codeForm.code, { reward = r, days = days }) then
			say(`🎟 Code {string.upper(codeForm.code)} saved`)
			codeForm.code, codeForm.days = "", ""
			redraw()
		end
	end)
	local gr = row(list, 43)
	bound(box(gr, "👍 Likes (e.g. 2000)", 200), "likes", codeForm :: any)
	button(gr, "Save goal", 110, "green", function()
		local r = reward()
		local likes = amount(codeForm.likes)
		if not r then
			return
		end
		if not likes or likes < 1 then
			say("Type a number of likes.")
			return
		end
		if call("codes", "goal", likes, r) then
			say(`👍 Goal at {fmt(likes)} likes saved`)
			codeForm.likes = ""
			redraw()
		end
	end)

	heading(list, "🎟 Codes (each player can use each once)", 60)
	local codes = got.codes or {}
	if #codes == 0 then
		label(row(list, 61), "No codes yet.", 300)
	end
	for i, c in codes do
		local r = row(list, 61 + i)
		local ends = ""
		if c.ends then
			local left_ = c.ends - now
			ends = if left_ <= 0 then " · ended" elseif left_ < 86400000 then ` · ends in {math.ceil(left_ / 3600000)}h` else ` · ends in {math.floor(left_ / 86400000)}d`
		end
		label(r, `{c.code}: {c.text}{ends}`, 380)
		careful(r, "Remove", 90, function()
			if call("codes", "remove", c.code) then
				say(`Removed {c.code}`)
				redraw()
			end
		end)
	end

	heading(list, "Testing", 200)
	local fr = row(list, 201)
	bound(box(fr, "Like floor (0 = off)", 170), "floor", codeForm :: any)
	button(fr, "Set floor", 100, "garage", function()
		local n = amount(codeForm.floor)
		if not n or n < 0 then
			say("Type a number of likes.")
			return
		end
		if call("codes", "floor", n) then
			say(if n > 0 then `Likes count as at least {fmt(n)}` else "Floor off")
			codeForm.floor = ""
			redraw()
		end
	end)
	button(fr, "Check likes now", 150, "garage", function()
		if call("codes", "poll") then
			redraw()
		end
	end)
end

local BUILD = { money = pageMoney, items = pageItems, world = pageWorld, move = pageMove, people = pagePeople, live = pageLive, codes = pageCodes }

-- ---------- The panel ----------
local page = "money"
local open: Instance? = nil
local tabsFrame: Frame? = nil
local pageScroller: ScrollingFrame? = nil
local whoLabel: TextLabel? = nil

local function close()
	if open then
		open:Destroy()
		open = nil
	end
	tabsFrame, pageScroller, whoLabel = nil, nil, nil
end

-- The panel opens once (with Ui.panel's open motion); switching tabs, changing player or pressing a
-- button only redraws what changed inside it, so the sheet never closes and reopens (Kegan,
-- 2026-12-18: "each tab ... makes the container glitch out"). The new page is built after the
-- server's numbers come back, then swapped in, so there's no blank moment either.
local drawn = 0 -- the latest redraw; an older one still waiting on the server gives way
local fill: (keepScroll: boolean, fetched: boolean?) -> ()

local function name(): string
	local c = targetCard()
	return if c then `{c.display} (@{c.name})` else "?"
end

local function clear(frame: Instance)
	for _, c in frame:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
end

fill = function(keepScroll: boolean, fetched: boolean?)
	drawn += 1
	local mine = drawn
	if not fetched then
		refresh()
	end
	local tabs, scroller, who = tabsFrame, pageScroller, whoLabel
	if mine ~= drawn or not (open and tabs and scroller and who and scroller.Parent) then
		return
	end
	who.Text = `Player: {name()}`
	clear(tabs)
	for i, p in PAGES do
		button(tabs, p.label, 70, if p.id == page then "green" else "grey", function()
			if page ~= p.id then
				page = p.id
				fill(false)
			end
		end, i)
	end
	local at = scroller.CanvasPosition
	clear(scroller)
	local ok, err = pcall(BUILD[page], scroller, function()
		fill(true)
	end)
	if not ok then
		warn(`[Cartopia] admin page {page}: {err}`)
	end
	scroller.CanvasPosition = if keepScroll then at else Vector2.zero
end

local function show()
	if open then
		fill(true)
		return
	end
	refresh()
	if open then
		return
	end
	local overlay, _sheet, body = Ui.panel(holder, "Admin", { onClose = close, width = 560, height = 700 })
	open = overlay

	-- Whose town: the chosen player, with arrows through everyone here.
	local top = row(body, 0, 40)
	top.Parent = body
	top.Size = UDim2.new(1, 0, 0, 40)
	whoLabel = label(top, `Player: {name()}`, 330)
	local function step(by: number)
		local list = info.players
		if #list == 0 then
			return
		end
		local at = 1
		for i, p in list do
			if p.userId == target then
				at = i
			end
		end
		target = list[((at - 1 + by) % #list) + 1].userId
		fill(false)
	end
	button(top, "◀", 44, "garage", function()
		step(-1)
	end)
	button(top, "▶", 44, "garage", function()
		step(1)
	end)
	button(top, "Me", 50, "green", function()
		target = player.UserId
		fill(false)
	end)

	-- The page tabs, and the page under them (both filled by fill).
	tabsFrame = Ui.new("Frame", { Name = "Pages", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 36), Parent = body }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	pageScroller = Ui.scroller({ Name = "Page", Position = UDim2.fromOffset(0, 90), Size = UDim2.new(1, 0, 1, -90), Parent = body })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = pageScroller })
	fill(false, true)
end

-- The little button only the admin has: a spanner on the left edge, under the top bar.
local toggle = Ui.button({ Name = "AdminButton", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(40, 40), Parent = holder }, "navy", function()
	if open then
		close()
	else
		show()
	end
end, { radius = 12, stroke = 2, drop = 2, text = "🛠", textSize = 20 })
toggle:SetAttribute("NoMotion", true)

-- It sits just under the HUD's Robux STORE button (or the counters), in the strip on the left that
-- nothing else uses, and steps aside while any menu, page or pop-up covers the screen: it sat over
-- the Cars list and the STORE label on a phone (Kegan, 2026-12-14: "somewhere that doesn't
-- interfere with any menu or my HUD whatsoever"). Shown again with the admin panel open, to close it.
local toggleHolder = toggle :: GuiObject
local function placeToggle()
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	if not (root and root:IsA("GuiObject")) then
		return
	end
	local screen = root.AbsoluteSize
	-- A menu covers the screen with something you can see or tap (a dimmed backdrop, a tap-away
	-- button). Empty full-screen layers don't count: the reward fly-to-HUD layer (Popups/Fly) stays
	-- in the HUD after the first reward and hid this button for good (Kegan, 2026-12-18).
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
	local covered = false
	for _, c in root:GetChildren() do
		if covers(c, 2) then
			covered = true
			break
		end
	end
	local scale = root:FindFirstChildOfClass("UIScale")
	local s = if scale then scale.Scale else 1
	-- The button lives in the HUD's own top-left block, in the HUD's units, so it lines up with
	-- STORE and scales with it on every screen (measured from this screen it sat over the STORE
	-- label on Kegan's laptop, 2026-12-18). Centred under the STORE tile, a clear gap below its label.
	local left = root:FindFirstChild("Left")
	if left and toggleHolder.Parent ~= left then
		toggleHolder.Parent = left
	end
	local function bottom(name: string): number?
		local g = left and left:FindFirstChild(name)
		if g and g:IsA("GuiObject") and g.Visible then
			return g.Position.Y.Offset + g.Size.Y.Offset
		end
		return nil
	end
	local store = left and left:FindFirstChild("RobuxStore")
	local storeBottom = bottom("RobuxStore")
	-- (RobuxStore is 84 wide with its 72 tile 6 in: the tile's middle is 46 from Left's edge.)
	local midX = if store and store:IsA("GuiObject") then store.Position.X.Offset + store.Size.X.Offset / 2 else 46
	local y = storeBottom or bottom("HubEventPill") or bottom("Pills") or 134
	toggleHolder.AnchorPoint = Vector2.new(0.5, 0)
	toggleHolder.Position = UDim2.fromOffset(midX, y + 12)
	toggleHolder.Visible = open ~= nil or not covered
	-- The fly chip: under the admin button, its left edge on the STORE tile's, out of menus' way.
	menuCovered = covered
	if left and flyChip.Parent ~= left then
		flyChip.Parent = left
	end
	flyChip.AnchorPoint = Vector2.new(0, 0)
	flyChip.Position = UDim2.fromOffset(midX - 36, y + 12 + 40 + 12)
	flyChip.Visible = flying and not covered and open == nil
end
task.spawn(function()
	while toggle.Parent do
		pcall(placeToggle)
		task.wait(0.2)
	end
end)

toastLabel = Ui.text({
	Name = "AdminToast",
	Visible = false,
	Text = "",
	TextSize = 16,
	Body = true,
	ZIndex = 60,
	TextWrapped = true,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -24),
	Size = UDim2.fromOffset(520, 44),
	BackgroundTransparency = 0.2,
	BackgroundColor3 = Color3.fromHex("#0a1630"),
	Parent = holder,
})
Ui.corner(10).Parent = toastLabel :: any
