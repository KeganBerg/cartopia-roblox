--!strict
-- Racing licence tests at the Cartopia Raceway, on this player's screen (server/Licences judges
-- them, shared/Licences has the six tests; Kegan's pick, 2026-12-15):
--   - LicenceRun.take(ctx, n): the Race menu's TAKE TEST asks the server, which puts the car on
--     the track a few studs before the test's start;
--   - the test card in the top-centre stack (client/RacewayHud.layout): the licence, what to do,
--     the clock against par, the drift meter or the STOP sign;
--   - the test's own marks painted on the track while it runs (start and finish strips, the stop
--     box, the drift zone's cones), only for this player;
--   - the result card: passed (the licence and the chapter it opened, confetti) or not (why, and
--     TRY AGAIN);
--   - LicenceRun.badge(): the licence itself, as the Race menu and the result card draw it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local L = require(Shared:WaitForChild("Licences")) :: any
local R = require(Shared:WaitForChild("Raceway")) :: any
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Juice = require(script.Parent.Juice)
local RaceLock = require(script.Parent.RaceLock)
local RacewayHud = require(script.Parent.RacewayHud) :: any
local Kit = require(script.Parent.Popups.Kit) :: any

local LicenceRun = {}

local player = Players.LocalPlayer
local ctxRef: any = nil
local fn: RemoteFunction? = nil
local current: any = nil -- { n, par, startAt?, stop?, drifted }
local card: Frame? = nil
local clockLabel: TextLabel? = nil
local subLabel: TextLabel? = nil
local meter: Frame? = nil
local meterFill: Frame? = nil
local marks: Folder? = nil
local clockConn: RBXScriptConnection? = nil

local INK = Color3.fromHex("#14213d")

local function root(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function remote(): RemoteFunction?
	if fn then
		return fn
	end
	local remotes = ReplicatedStorage:FindFirstChild("Cartopia")
	local f = remotes and remotes:FindFirstChild("Licence")
	if f and f:IsA("RemoteFunction") then
		fn = f
	end
	return fn
end

-- ── The licence itself ──────────────────────────────────────────────────────────────────────

-- A licence card: its colour, a chequered strip, LICENCE over its short name. w x h, at pos.
-- dim: not held yet (greyed, with a lock).
function LicenceRun.badge(parent: Instance, n: number, size: UDim2, pos: UDim2?, dim: boolean?): Frame
	local lic = L.LIST[n]
	local c = Color3.fromHex(lic.color)
	local dark = c:Lerp(Color3.new(0, 0, 0), 0.45)
	local face = Ui.new("Frame", { Name = "Licence", Size = size, Position = pos or UDim2.new(), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, Parent = parent }, {
		Ui.corner(10),
		Ui.stroke(2.5, if dim then Color3.fromHex("#5d6b82") else dark),
	})
	local g = Ui.new("UIGradient", {
		Color = ColorSequence.new(if dim then Color3.fromHex("#8a96a8") else c:Lerp(Color3.new(1, 1, 1), 0.25), if dim then Color3.fromHex("#5d6b82") else c),
		Rotation = 90,
		Parent = face,
	})
	local _ = g
	-- The chequered strip down the left edge.
	local strip = Ui.new("Frame", { Name = "Strip", Size = UDim2.new(0.16, 0, 1, 0), BackgroundTransparency = 1, Parent = face })
	for row = 0, 5 do
		for col = 0, 1 do
			if (row + col) % 2 == 0 then
				Ui.new("Frame", { BorderSizePixel = 0, BackgroundColor3 = INK, BackgroundTransparency = 0.15, Position = UDim2.fromScale(col * 0.5, row / 6), Size = UDim2.fromScale(0.5, 1 / 6), Parent = strip })
			end
		end
	end
	-- Text sized from the card's own size (Luckiest Guy letters are ~0.62 of their height wide).
	local w, h = size.X.Offset, size.Y.Offset
	-- (A locked card keeps its words clear of the padlock in the top right corner.)
	local tw = if dim then 0.6 else 0.78
	local function fit(text: string, share: number): number
		return math.floor(math.min(h * share, w * (tw - 0.04) / (#text * 0.62)))
	end
	Ui.text({ Name = "Word", Text = "LICENCE", TextSize = fit("LICENCE", 0.24), Position = UDim2.fromScale(0.19, 0.1), Size = UDim2.fromScale(tw, 0.32), Stroke = if h >= 60 then 2 else 1.5, Parent = face })
	Ui.text({ Name = "Short", Text = lic.short, TextSize = fit(lic.short, 0.36), Position = UDim2.fromScale(0.19, 0.44), Size = UDim2.fromScale(tw, 0.44), Stroke = 2, Shadow = 2, Parent = face })
	if dim then
		Ui.new("Frame", { Name = "Shade", BorderSizePixel = 0, BackgroundColor3 = INK, BackgroundTransparency = 0.55, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = face })
		-- (A small padlock in the corner, clear of the words.)
		local l = math.floor(h * 0.28)
		Ui.text({ Name = "Lock", Text = "🔒", TextSize = l, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 3), Size = UDim2.fromOffset(l + 4, l + 4), ZIndex = 6, Parent = face })
	end
	return face
end

-- ── Marks on the track ──────────────────────────────────────────────────────────────────────

local SURFACE = R.FLOOR_Y + (R.TOP - R.GROUND) + 0.06 -- just over the painted asphalt

-- A flat strip across the track at s (track space), w along the lap, colour, see-through.
local function strip(folder: Instance, s: number, along: number, across: number, color: Color3, alpha: number, name: string)
	local x, z, dx, dz = R.at(s)
	local wx, wz = R.toWorld(x, z)
	local fx, fz = R.turnToWorld(dx, dz)
	local at = Vector3.new(wx, SURFACE, wz)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = alpha
	p.Size = Vector3.new(across, 0.1, along)
	p.CFrame = CFrame.lookAt(at, at + Vector3.new(fx, 0, fz))
	p.Parent = folder
end

-- A traffic cone at s, `side` studs right of the middle (negative: left).
local function cone(folder: Instance, s: number, side: number)
	local x, z, dx, dz = R.at(s)
	local lx, lz = x - dz * side, z + dx * side
	local wx, wz = R.toWorld(lx, lz)
	local base = Instance.new("Part")
	base.Name = "ConeBase"
	base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch = true, false, false, false
	base.Color = Color3.fromHex("#1b1b1b")
	base.Size = Vector3.new(2.6, 0.3, 2.6)
	base.CFrame = CFrame.new(wx, SURFACE + 0.15, wz)
	base.Parent = folder
	local body = Instance.new("Part")
	body.Name = "Cone"
	body.Shape = Enum.PartType.Cylinder
	body.Anchored, body.CanCollide, body.CanQuery, body.CanTouch = true, false, false, false
	body.Color = Color3.fromHex("#ff6d00")
	body.Material = Enum.Material.SmoothPlastic
	body.Size = Vector3.new(3, 1.4, 1.4)
	body.CFrame = CFrame.new(wx, SURFACE + 1.8, wz) * CFrame.Angles(0, 0, math.rad(90))
	body.Parent = folder
	local band = body:Clone()
	band.Name = "ConeBand"
	band.Color = Ui.WHITE
	band.Size = Vector3.new(0.5, 1.5, 1.5)
	band.CFrame = CFrame.new(wx, SURFACE + 2.1, wz) * CFrame.Angles(0, 0, math.rad(90))
	band.Parent = folder
end

local function clearMarks()
	if marks then
		marks:Destroy()
		marks = nil
	end
end

local function drawMarks(test: any)
	clearMarks()
	local folder = Instance.new("Folder")
	folder.Name = "LicenceMarks"
	local across = R.HALF * 2
	local GREEN, RED, GOLD = Color3.fromHex("#3cc85a"), Color3.fromHex("#ff3b5c"), Color3.fromHex("#ffd23f")
	-- (A lap starts and ends on the real start line: no strips for it.)
	if test.kind ~= "lap" then
		strip(folder, test.from, 3, across, GREEN, 0.35, "Start")
	end
	if test.kind == "sector" or test.kind == "drift" then
		strip(folder, test.to, 3, across, RED, 0.35, "Finish")
	end
	if test.box then
		local b0, b1 = test.box[1], test.box[2]
		local mid, len = (b0 + b1) / 2, b1 - b0
		strip(folder, mid, len, across - 4, GOLD, 0.8, "Box")
		strip(folder, b0, 1.2, across, GOLD, 0.1, "BoxIn")
		strip(folder, b1, 1.2, across, GOLD, 0.1, "BoxOut")
		for _, s in { b0, b1 } do
			cone(folder, s, R.HALF + 2)
			cone(folder, s, -(R.HALF + 2))
		end
	end
	if test.drift then
		local d0, d1 = test.drift[1], test.drift[2]
		local s = d0
		while s <= d1 do
			cone(folder, s, R.EDGE + 3)
			cone(folder, s, -(R.EDGE + 3))
			s += 35
		end
		strip(folder, d0, 1.2, across, GOLD, 0.1, "DriftIn")
		strip(folder, d1, 1.2, across, GOLD, 0.1, "DriftOut")
	end
	folder.Parent = workspace
	marks = folder
end

-- ── The test card ───────────────────────────────────────────────────────────────────────────

local function hideCard()
	if clockConn then
		clockConn:Disconnect()
		clockConn = nil
	end
	if card then
		card:Destroy()
		card, clockLabel, subLabel, meter, meterFill = nil, nil, nil, nil, nil
		RacewayHud.layout()
	end
end

local function quit()
	local f = remote()
	if f then
		task.spawn(function()
			pcall(f.InvokeServer, f, "quit")
		end)
	end
end

local function setSub(text: string, color: Color3?)
	if subLabel then
		Ui.setText(subLabel, text)
		subLabel.TextColor3 = color or Color3.fromHex("#ffd23f")
	end
end

local function showCard(n: number, par: number)
	hideCard()
	local parent = root()
	if not parent then
		return
	end
	local lic = L.LIST[n]
	local drift = lic.test.kind == "drift"
	local h = if drift then 132 else 112
	local shadow, face = Ui.shadowed({
		Name = "LicenceTest",
		ZIndex = 40,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 136),
		Size = UDim2.fromOffset(320, h),
		Parent = parent,
	}, { radius = 16, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
	Ui.gradient("#24345c", "#14213d").Parent = face
	LicenceRun.badge(face, n, UDim2.fromOffset(74, 46), UDim2.fromOffset(12, 12))
	Ui.text({ Name = "What", Text = string.upper(lic.what), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(96, 10), Size = UDim2.new(1, -108, 0, 22), TextColor3 = Color3.fromHex(lic.color), Stroke = 1.5, TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })
	clockLabel = Ui.text({ Name = "Clock", Text = "0.0", TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(96, 32), Size = UDim2.fromOffset(110, 32), Stroke = 2, Shadow = 2, Parent = face })
	Ui.text({ Name = "Par", Text = `PAR {L.clock(par)}`, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 38), Size = UDim2.fromOffset(120, 24), TextColor3 = Color3.fromHex("#c6d7ee"), Parent = face })
	subLabel = Ui.text({ Name = "Do", Text = "", Body = true, Weight = "heavy", TextSize = 16, Position = UDim2.fromOffset(10, 72), Size = UDim2.new(1, -20, 0, 20), TextColor3 = Color3.fromHex("#ffd23f"), Parent = face })
	if drift then
		meter = Ui.new("Frame", { Name = "Drift", Position = UDim2.fromOffset(14, 100), Size = UDim2.new(1, -28, 0, 14), BackgroundColor3 = Color3.fromHex("#0b1428"), Parent = face }, { Ui.corner(7), Ui.stroke(1.5, Color3.fromHex("#3a4f7a")) })
		meterFill = Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromHex("#ffb300"), Parent = meter }, { Ui.corner(7) }), 14)
	end
	card = shadow
	Motion.pop(shadow)
	RacewayHud.layout()
end

-- ── The result card ─────────────────────────────────────────────────────────────────────────

local function result(e: any)
	local ctx = ctxRef
	if not ctx then
		return
	end
	local n = e.n
	local lic = L.LIST[n]
	if not lic then
		return
	end
	local W = 360
	local pass = e.pass == true
	local h = 18 + 34 + 12 + 96 + 14 + 30 + (if pass and e.chapter then 30 else 0) + (if not pass and e.why then 30 else 0) + 18 + 44 + 18
	local overlay = Kit.overlay(ctx, pass)
	local shadow, face = Ui.shadowed({ Name = "LicenceResult", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, h), ZIndex = 2, Parent = overlay }, {
		radius = 22,
		stroke = 4,
		drop = 0,
		dark = 0.25,
		color = Kit.PANEL,
		strokeColor = if pass then Kit.GOLD else Color3.fromHex("#90a4c3"),
		class = "TextButton",
	})
	face.Selectable = false
	Kit.popIn(shadow)
	local y = 18
	Ui.text({ Name = "Title", Text = if pass then "LICENCE PASSED!" else "TEST FAILED", TextSize = 30, TextColor3 = if pass then Color3.fromHex("#2e7d32") else Color3.fromHex("#c62828"), Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 34), Parent = face })
	y += 34 + 12
	local badge = LicenceRun.badge(face, n, UDim2.fromOffset(156, 96), UDim2.new(0.5, -78, 0, y), not pass)
	y += 96 + 14
	local timeText = if e.time then `{L.clock(e.time)}  (par {L.clock(e.par or 0)})` else `Par {L.clock(e.par or 0)}`
	Ui.text({ Name = "Time", Text = timeText, TextSize = 24, TextColor3 = Ui.INK, Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 28), Parent = face })
	y += 30
	if pass and e.chapter then
		Ui.text({ Name = "Opened", Text = `🔓 {e.chapter} is open!`, Body = true, Weight = "heavy", TextSize = 20, TextColor3 = Color3.fromHex("#1565c0"), Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 26), Parent = face })
		y += 30
	elseif not pass and e.why then
		Ui.text({ Name = "Why", Text = e.why, Body = true, Weight = "heavy", TextSize = 20, TextColor3 = Color3.fromHex("#c62828"), Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 26), Parent = face })
		y += 30
	end
	y += 18
	local function close()
		Kit.dismiss(overlay)
	end
	if pass then
		Kit.buttons(face, y, {
			{ text = "Later", kind = "garage", go = close },
			{ text = "Race it!", go = function()
				close()
				ctx.open("race", "campaign")
			end },
		})
		Sfx.win()
		task.delay(0.5, function() -- (as the badge lands)
			local at = Juice.centerOf(badge)
			if at then
				Juice.confetti(at, { count = 50, power = 1 })
				Juice.sparkles(at, { count = 10, spread = 2.5 })
			end
		end)
	else
		Kit.buttons(face, y, {
			{ text = "Leave", kind = "garage", go = close },
			{ text = "Try again", go = function()
				close()
				LicenceRun.take(ctx, n)
			end },
		})
		Sfx.lose()
	end
	;(require(script.Parent.WinScreen) :: any).reveal(face, { head = { badge } })
end

-- ── The run ─────────────────────────────────────────────────────────────────────────────────

local function stopRun()
	current = nil
	hideCard()
	clearMarks()
	RaceLock.set("licence", nil)
end

local function onEvent(e: any)
	if type(e) ~= "table" then
		return
	end
	if e.op == "start" then
		local lic = L.LIST[e.n]
		if not lic then
			return
		end
		current = { n = e.n, par = e.par, drifted = 0 }
		showCard(e.n, e.par)
		drawMarks(lic.test)
		setSub(if lic.test.kind == "lap" then "Drive over the start line to begin" else "Drive over the green line to begin")
		-- No EXIT mid-test: LEAVE RACE ends it (client/GetIn).
		RaceLock.set("licence", quit)
	elseif e.op == "go" and current then
		current.startAt = os.clock()
		Sfx.countdown(true)
		local lic = L.LIST[current.n]
		setSub(lic.steps[#lic.steps], Ui.WHITE)
		if clockConn then
			clockConn:Disconnect()
		end
		clockConn = RunService.Heartbeat:Connect(function()
			if current and current.startAt and clockLabel and not current.stop then
				local t = os.clock() - current.startAt
				Ui.setText(clockLabel, L.clock(t))
				clockLabel.TextColor3 = if t > current.par then Color3.fromHex("#ff5c6c") else Ui.WHITE
			end
		end)
	elseif e.op == "tick" and current then
		-- The server's clock is the one that counts: line ours up with it.
		if type(e.t) == "number" then
			current.startAt = os.clock() - e.t
		end
		local lic = L.LIST[current.n]
		if lic.test.kind == "drift" and meterFill then
			local need = lic.test.need or 1
			local share = math.clamp((e.drifted or 0) / need, 0, 1)
			meterFill.Size = UDim2.fromScale(share, 1)
			meterFill.BackgroundColor3 = if share >= 1 then Color3.fromHex("#3cc85a") else Color3.fromHex("#ffb300")
			setSub(if share >= 1 then "Drift done! Now to the red line" else `Drift {string.format("%.1f", e.drifted or 0)} / {need} s`, if share >= 1 then Color3.fromHex("#7dff9a") else nil)
		end
		if e.stop and not current.stop then
			current.stop = true
			setSub("STOP IN THE BOX!", Color3.fromHex("#ffd23f"))
		end
	elseif e.op == "done" then
		stopRun()
		result(e)
	end
end

-- TAKE TEST (the Race menu's licence card): closes the menus once the car is on the track.
function LicenceRun.take(ctx: any, n: number)
	ctxRef = ctx
	local f = remote()
	if not f then
		return
	end
	local ok, res, why = pcall(f.InvokeServer, f, "take", n)
	if ok and res then
		ctx.close()
	else
		ctx.toast(if ok and type(why) == "string" then why else "Couldn't start the test: try again")
	end
end

function LicenceRun.setCtx(ctx: any)
	ctxRef = ctx
end

function LicenceRun.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local ev = remotes:WaitForChild("LicenceRun", 60) :: RemoteEvent?
		if ev then
			ev.OnClientEvent:Connect(onEvent)
		end
	end)
end

LicenceRun._onEvent = onEvent
LicenceRun._result = result

return LicenceRun
