--!strict
-- Strange Signals' radios and telescope (the Star Circle secret's long chain, shared/StarCircle;
-- server/StarCircle checks): at each cliff camp's old radio, on that step, E (or a tap) opens its
-- dial: turn it until the static clears and the voice reads out its number. At Stargazer Point's
-- telescope, at night, the sky: aim it by the three numbers, then tap each of the four star signs
-- (from the crop circles) and the stars it matches. Then a star falls into the south woods, and its
-- crater smokes and glows until the car in it is found.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Star = require(Shared:WaitForChild("StarCircle")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local StarCircle = {}

local INK = Color3.fromHex("#1d2b4f")
local NAVY = Color3.fromHex("#0b1030")
local LCD = Color3.fromHex("#9dffb0")
local GOLDEN = Color3.fromHex("#ffd54f")

-- The quest's step that needs a key, and the step itself.
local function stepFor(key: string): (number, any)
	for i, s in Quests.byId.circle.steps do
		if s.needs == key then
			return i, s
		end
	end
	return 0, nil
end

local function stepNow(): number
	local p = Quests.decode(Players.LocalPlayer:GetAttribute("SideQuests") :: string?)
	return p.circle or 0
end

-- A button that repeats while held (a dial's arrows): one step on the press, then faster.
local function holdButton(parent: Instance, text: string, x: number, y: number, w: number, h: number, go: () -> ()): TextButton
	local b = Ui.new("TextButton", {
		Name = "Btn",
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = Color3.fromHex("#3f7bd9"),
		Parent = parent,
	}, { Ui.corner(12), Ui.stroke(2.5, INK), Ui.gradient("#5b95ee", "#2f63bd") }) :: TextButton
	Ui.text({ Text = text, TextSize = 24, Size = UDim2.fromScale(1, 1), Parent = b })
	local held = 0
	b.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		held += 1
		local mine = held
		go()
		task.delay(0.4, function()
			local gap = 0.12
			while held == mine do
				go()
				task.wait(gap)
				gap = math.max(0.03, gap * 0.85)
			end
		end)
	end)
	b.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			held += 1
		end
	end)
	b.MouseLeave:Connect(function()
		held += 1
	end)
	return b
end

-- Shrinks a card to fit a phone held upright (as Popups/SecretPrize).
local function fitHolder(ctx: any, overlay: Instance, w: number, h: number): Frame
	local hud = (ctx.gui :: Instance):FindFirstChildOfClass("UIScale") :: UIScale?
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local hs = if hud then hud.Scale else 1
	local fit = math.min(1, (view.X / hs - 24) / w, (view.Y / hs - 24) / h)
	local holder = Ui.new("Frame", { Name = "Fit", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, ZIndex = 2, Parent = overlay })
	Ui.new("UIScale", { Scale = fit, Parent = holder })
	return holder
end

local function card(ctx: any, w: number, h: number): (TextButton, Frame)
	local overlay = Kit.overlay(ctx, false)
	local holder = fitHolder(ctx, overlay, w, h)
	local shadow, face = Ui.shadowed({ Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, h), ZIndex = 2, Parent = holder }, {
		radius = 22,
		stroke = 4,
		drop = 0,
		dark = 0.25,
		color = Kit.PANEL,
		strokeColor = Kit.GOLD,
		class = "TextButton",
	})
	face.Selectable = false
	Kit.popIn(shadow)
	return overlay, face
end

-- On a phone held sideways the card fills the screen's height, and Roblox's own menu and chat buttons
-- lay over its corner: there it's fitted under the top bar instead, as the menus are.
local function clearTopbar(overlay: Instance, w: number, h: number)
	local holder = overlay:FindFirstChild("Fit") :: Frame?
	local scale = holder and holder:FindFirstChildOfClass("UIScale")
	local left, bar = Ui.topbarInset()
	if not holder or not scale or bar <= 0 then
		return
	end
	local hud = Ui.scaleOf(overlay)
	local view = if workspace.CurrentCamera then workspace.CurrentCamera.ViewportSize / hud else Vector2.new(1280, 720)
	local units = bar / hud + 4
	if (view.X - w * scale.Scale) / 2 >= left / hud + 8 or (view.Y - h * scale.Scale) / 2 >= units then
		return
	end
	scale.Scale = math.min(scale.Scale, (view.Y - units - 12) / h)
	-- (In the middle of what's under the bar, 4 of it kept for the card's own edge.)
	holder.Position = UDim2.new(0.5, 0, 0.5, (units - 8) / 2)
end

-- A line between two points in a frame (px).
local function segment(parent: Instance, x0: number, y0: number, x1: number, y1: number, w: number, color: Color3, t: number?): Frame
	local dx, dy = x1 - x0, y1 - y0
	local len = math.sqrt(dx * dx + dy * dy)
	return Ui.new("Frame", {
		Name = "Line",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset((x0 + x1) / 2, (y0 + y1) / 2),
		Size = UDim2.fromOffset(len, w),
		Rotation = math.deg(math.atan2(dy, dx)),
		BackgroundColor3 = color,
		BackgroundTransparency = t or 0,
		BorderSizePixel = 0,
		Parent = parent,
	}, { Ui.corner(w / 2) })
end

-- A star sign drawn small in a box (a crop circle's sign, on its card).
local function drawSign(parent: Instance, sign: any, size: number, color: Color3)
	local function at(p: { number }): (number, number)
		return size / 2 + p[1] * size * 0.4, size / 2 - p[2] * size * 0.4
	end
	for _, l in sign.lines do
		local x0, y0 = at(sign.stars[l[1]])
		local x1, y1 = at(sign.stars[l[2]])
		segment(parent, x0, y0, x1, y1, 2, color, 0.35)
	end
	for _, p in sign.stars do
		local x, y = at(p)
		Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = color, Parent = parent }, { Ui.round() })
	end
end

-- (Shared with the other secrets' puzzle cards: Popups/CityKey.)
StarCircle.holdButton = holdButton
StarCircle.card = card
StarCircle.clearTopbar = clearTopbar
StarCircle.INK, StarCircle.NAVY, StarCircle.LCD, StarCircle.GOLDEN = INK, NAVY, LCD, GOLDEN

-- ---------------------------------------------------------------------------------------------
-- The radio's dial.

local RW, RH = 560, 400

-- (preset: where the dial starts, for previews.)
function StarCircle.radio(ctx: any, kind: string, remote: RemoteEvent?, done: (() -> ())?, preset: number?)
	local r = Star.radioByKind[kind]
	local freq = preset or 98.0
	local heard = false
	local overlay, face = card(ctx, RW, RH)
	local function close()
		Kit.dismiss(overlay)
		if done then
			done()
		end
	end
	Kit.title(face, `📻 {r.camp}`, 16, 28)
	-- (What to listen for: nobody gives the frequency away.)
	Ui.text({ Text = "Somewhere on the band, a voice reads numbers.", Body = true, TextSize = 19, TextColor3 = INK, Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 24), Parent = face })

	-- The readout and the signal meter.
	local lcd = Ui.new("Frame", { Name = "Lcd", Position = UDim2.fromOffset(24, 88), Size = UDim2.fromOffset(RW - 48, 78), BackgroundColor3 = NAVY, Parent = face }, { Ui.corner(14), Ui.stroke(3, INK), Ui.gradient("#13204a", "#070b1f") })
	local readout = Ui.text({ Name = "Freq", Text = "", TextSize = 46, TextColor3 = LCD, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(20, 0), Size = UDim2.fromOffset(260, 78), Parent = lcd })
	local bars: { Frame } = {}
	for k = 1, 10 do
		local h = 14 + k * 4.4
		table.insert(bars, Ui.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromOffset(RW - 48 - 20 - (11 - k) * 17, 64), Size = UDim2.fromOffset(11, h), BackgroundColor3 = LCD, Parent = lcd }, { Ui.corner(3) }))
	end

	-- The dial's band: ticks every megahertz, numbers every four, the red needle.
	local TX, TY, TW = 36, 182, RW - 72
	local band = Ui.new("TextButton", { Name = "Band", Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(TX - 10, TY - 6), Size = UDim2.fromOffset(TW + 20, 58), BackgroundColor3 = Color3.fromHex("#f3e2b8"), Parent = face }, { Ui.corner(12), Ui.stroke(2.5, INK) }) :: TextButton
	local span = Star.FM_HI - Star.FM_LO
	local function xOf(f: number): number
		return 10 + (f - Star.FM_LO) / span * TW
	end
	for mhz = 88, 108 do
		local x = xOf(mhz)
		local big = mhz % 4 == 0
		Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, 6), Size = UDim2.fromOffset(2, if big then 16 else 9), BackgroundColor3 = INK, BorderSizePixel = 0, Parent = band })
		if big then
			-- (The two end numbers line up with their tick's outer side, so they stay on the band.)
			local edge = if mhz == 88 then 0 elseif mhz == 108 then 1 else 0.5
			local at = if mhz == 88 then x - 2 elseif mhz == 108 then x + 2 else x
			Ui.text({ Text = tostring(mhz), Body = true, TextSize = 16, TextColor3 = INK, TextXAlignment = if edge == 0 then Enum.TextXAlignment.Left elseif edge == 1 then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(edge, 0), Position = UDim2.fromOffset(at, 26), Size = UDim2.fromOffset(40, 20), Parent = band })
		end
	end
	local needle = Ui.new("Frame", { Name = "Needle", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(xOf(freq), 2), Size = UDim2.fromOffset(4, 52), BackgroundColor3 = Color3.fromHex("#e53935"), BorderSizePixel = 0, Parent = band }, { Ui.corner(2) })

	local voice = Ui.text({ Name = "Voice", Text = "", Body = true, TextSize = 22, TextColor3 = INK, Position = UDim2.fromOffset(20, 302), Size = UDim2.new(1, -40, 0, 26), Parent = face })

	local sent = -1
	local function show()
		readout.Text = string.format("%.1f FM", freq)
		needle.Position = UDim2.fromOffset(xOf(freq), 2)
		local sig, other = Star.station(kind, freq)
		for k, b in bars do
			b.BackgroundTransparency = if sig * 10 >= k - 0.5 then 0 else 0.8
		end
		if heard then
			voice.Text = `'{string.lower(r.what)}... {r.words}'`
			voice.TextColor3 = Color3.fromHex("#2e7d32")
		elseif other and sig > 0.35 then
			-- Another station: music or talk, not the numbers.
			voice.Text = other
			voice.TextColor3 = Color3.fromHex("#5a6b8c")
			voice.TextTransparency = 0.5 - sig * 0.5
		elseif sig > 0.05 then
			voice.Text = if sig > 0.6 then "a voice reading numbers, under the static..." else "kssshhh..."
			voice.TextColor3 = INK
			voice.TextTransparency = 0.6 - sig * 0.6
		else
			voice.Text = "kssshhh..."
			voice.TextColor3 = INK
			voice.TextTransparency = 0.6
		end
		-- On it: the server checks and the voice reads the number out.
		if not heard and Star.tuned(kind, freq) and sent ~= freq and remote then
			sent = freq
			remote:FireServer("tune", kind, freq)
		end
	end
	local function set(f: number)
		local nf = Star.snapFreq(f)
		if nf ~= freq then
			freq = nf
			pcall(Sfx.wheel.tick)
		end
		show()
	end
	local dragging = false
	local function dragTo(x: number)
		local rel = (x - band.AbsolutePosition.X - 10) / math.max(1, band.AbsoluteSize.X - 20)
		set(Star.FM_LO + math.clamp(rel, 0, 1) * span)
	end
	band.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragTo(input.Position.X)
		end
	end)
	local moved = UserInputService.InputChanged:Connect(function(input: InputObject)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			dragTo(input.Position.X)
		end
	end)
	local ended = UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	-- The fine and coarse arrows.
	local BY, BW, BH = 248, 92, 44
	local gap = (RW - 48 - BW * 4) / 3
	for i, step in { -1, -0.1, 0.1, 1 } do
		local label = if step == -1 then "◀◀" elseif step < 0 then "◀" elseif step < 1 then "▶" else "▶▶"
		holdButton(face, label, 24 + (i - 1) * (BW + gap), BY, BW, BH, function()
			set(freq + step)
		end)
	end
	local reply: RBXScriptConnection? = nil
	if remote then
		reply = remote.OnClientEvent:Connect(function(action: string, k: string, ok: boolean)
			if action ~= "tune" or k ~= kind then
				return
			end
			if ok then
				heard = true
				pcall(Sfx.key)
				show()
			end
		end)
	end
	local function shut()
		moved:Disconnect()
		ended:Disconnect()
		if reply then
			reply:Disconnect()
		end
		close()
	end
	Kit.buttons(face, RH - 60, { { text = "Done", go = shut } })
	show()
end

-- ---------------------------------------------------------------------------------------------
-- The telescope.

local TW_, TH_ = 720, 460
local SKY_PX = 360

-- (preset: { aim, matches, picked } to start from, for previews.)
function StarCircle.telescope(ctx: any, remote: RemoteEvent?, done: (() -> ())?, preset: any?)
	local aim = if preset and preset.aim then preset.aim else { bearing = 180, height = 20, zoom = 1 }
	local matches: { [number]: string } = if preset and preset.matches then preset.matches else {}
	local picked: string? = if preset then preset.picked else nil
	local finished = false
	local overlay, face = card(ctx, TW_, TH_)
	local function close()
		Kit.dismiss(overlay)
		if done then
			done()
		end
	end
	-- The sky, on the left.
	local sky = Ui.new("Frame", { Name = "Sky", Position = UDim2.fromOffset(20, 20), Size = UDim2.fromOffset(SKY_PX, SKY_PX), BackgroundColor3 = NAVY, ClipsDescendants = true, Parent = face }, {
		Ui.round(),
		Ui.stroke(5, INK),
		Ui.gradient("#1b2a5c", "#060918"),
	})
	local layer: Frame? = nil

	-- The right column.
	local RX = SKY_PX + 44
	local RWIDTH = TW_ - RX - 20
	Ui.text({ Text = "🔭 Stargazer telescope", TextSize = 24, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(RX, 18), Size = UDim2.fromOffset(RWIDTH, 32), Parent = face })
	local values: { [string]: TextLabel } = {}
	local rows = {
		{ key = "bearing", name = "Bearing", lo = 0, hi = 359, wrap = true },
		{ key = "height", name = "Height", lo = 0, hi = 90 },
		{ key = "zoom", name = "Zoom", lo = 1, hi = 6 },
	}
	local redraw: () -> () = function() end
	for i, row in rows do
		local y = 58 + (i - 1) * 54
		Ui.text({ Text = row.name, Body = true, TextSize = 20, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(RX, y), Size = UDim2.fromOffset(100, 44), Parent = face })
		local function bump(d: number)
			if finished then
				return
			end
			local v = aim[row.key] + d
			if row.wrap then
				v = v % 360
			else
				v = math.clamp(v, row.lo, row.hi)
			end
			if v ~= aim[row.key] then
				aim[row.key] = v
				pcall(Sfx.wheel.tick)
				redraw()
			end
		end
		holdButton(face, "−", RX + 104, y, 48, 44, function()
			bump(-1)
		end)
		local box = Ui.new("Frame", { Position = UDim2.fromOffset(RX + 158, y), Size = UDim2.fromOffset(RWIDTH - 158 - 54, 44), BackgroundColor3 = NAVY, Parent = face }, { Ui.corner(10), Ui.stroke(2.5, INK) })
		values[row.key] = Ui.text({ Text = "", TextSize = 26, TextColor3 = LCD, Size = UDim2.fromScale(1, 1), Parent = box })
		holdButton(face, "+", RX + RWIDTH - 48, y, 48, 44, function()
			bump(1)
		end)
	end
	-- (The radios' numbers, written down.)
	local noted = {}
	for _, r in Star.RADIOS do
		table.insert(noted, `{r.what} {r.number}`)
	end
	local notes = `📝 {table.concat(noted, "  ")}`
	local ns = 18
	while ns > 14 and Ui.textWidth(notes, ns) > RWIDTH do
		ns -= 1
	end
	Ui.text({ Text = notes, Body = true, TextSize = ns, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(RX, 222), Size = UDim2.fromOffset(RWIDTH, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })

	-- The four signs from the crop circles: tap one, then its stars.
	local cards: { [string]: Frame } = {}
	local CS = 64
	local cgap = (RWIDTH - CS * 4) / 3
	for i, sign in Star.SIGNS do
		local c = Ui.new("TextButton", { Name = sign.id, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(RX + (i - 1) * (CS + cgap), 254), Size = UDim2.fromOffset(CS, CS), BackgroundColor3 = NAVY, Parent = face }, {
			Ui.corner(12),
			Ui.stroke(3, INK),
		}) :: TextButton
		drawSign(c, sign, CS, Color3.fromHex("#fff3c4"))
		c.Activated:Connect(function()
			if finished then
				return
			end
			picked = if picked == sign.id then nil else sign.id
			pcall(Sfx.click)
			redraw()
		end)
		cards[sign.id] = c :: any
	end
	local hint = Ui.text({ Name = "Hint", Text = "", Body = true, TextSize = 19, TextColor3 = INK, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(RX, 326), Size = UDim2.fromOffset(RWIDTH, 44), Parent = face })

	local reply: RBXScriptConnection? = nil
	local function trySend()
		if not remote or finished then
			return
		end
		for i = 1, #Star.SKY do
			if not matches[i] then
				return
			end
		end
		remote:FireServer("scope", aim.bearing, aim.height, aim.zoom, matches)
	end

	redraw = function()
		if layer then
			layer:Destroy()
		end
		local L = Ui.new("Frame", { Name = "Stars", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = sky }) :: Frame
		layer = L
		local fov = Star.FOV / aim.zoom
		local ppd = SKY_PX / fov
		local function px(b: number, h: number): (number, number)
			local db = ((b - aim.bearing + 180) % 360) - 180
			return SKY_PX / 2 + db * ppd, SKY_PX / 2 - (h - aim.height) * ppd
		end
		-- (Only inside the eyepiece's round view: a frame clips to its box, not its corners.)
		local R = SKY_PX / 2 - 5
		local function inView(x: number, y: number, pad: number): boolean
			return (x - SKY_PX / 2) ^ 2 + (y - SKY_PX / 2) ^ 2 <= (R - pad) ^ 2
		end
		-- The other stars: the brightest few hundred in view.
		local list = Star.stars(aim.bearing - fov / 2, aim.bearing + fov / 2, aim.height - fov / 2, aim.height + fov / 2)
		table.sort(list, function(a, b)
			return a[3] > b[3]
		end)
		for k = 1, math.min(#list, 150) do
			local s = list[k]
			local x, y = px(s[1], s[2])
			if not inView(x, y, 2) then
				continue
			end
			local size = 1.5 + s[3] * 2 * math.min(1.6, aim.zoom ^ 0.3)
			Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.6 - s[3] * 0.5, BorderSizePixel = 0, Parent = L }, { Ui.round() })
		end
		-- The signs' stars: brighter, a little gold; a matched sign's lines drawn in.
		local aimed = Star.aimed(aim.bearing, aim.height, aim.zoom)
		for i, slot in Star.SKY do
			local sign = Star.signById[slot.sign]
			local cx, cy = px(slot.bearing, slot.height)
			local half = slot.size * ppd
			if cx < -half or cx > SKY_PX + half or cy < -half or cy > SKY_PX + half then
				continue
			end
			local pts = {}
			for _, p in sign.stars do
				local x, y = cx + p[1] * half, cy - p[2] * half
				table.insert(pts, { x, y })
			end
			if matches[i] then
				for _, l in sign.lines do
					segment(L, pts[l[1]][1], pts[l[1]][2], pts[l[2]][1], pts[l[2]][2], 2, GOLDEN, 0.2)
				end
			end
			-- (Bright, with a soft halo: these are the stars that matter.)
			for _, p in pts do
				if not inView(p[1], p[2], 4) then
					continue
				end
				local size = math.clamp(3 + half * 0.06, 4, 8)
				Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(p[1], p[2]), Size = UDim2.fromOffset(size * 2.6, size * 2.6), BackgroundColor3 = GOLDEN, BackgroundTransparency = 0.8, BorderSizePixel = 0, Parent = L }, { Ui.round() })
				Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(p[1], p[2]), Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.fromHex("#fff8dc"), BorderSizePixel = 0, Parent = L }, { Ui.round() })
			end
			-- Tap the stars (only once the view's right: the signs are too small or half out before).
			if aimed then
				local hit = Ui.new("TextButton", { Name = `Slot{i}`, Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(half * 2.3, half * 2.3), BackgroundColor3 = GOLDEN, BackgroundTransparency = if matches[i] then 0.88 else 1, Parent = L }, {
					Ui.round(),
					Ui.stroke(2, GOLDEN, if picked and not matches[i] then 0.3 else 1),
				}) :: TextButton
				hit.Activated:Connect(function()
					if finished then
						return
					end
					if picked then
						-- (A sign used elsewhere moves here.)
						for j, s in matches do
							if s == picked then
								matches[j] = nil
							end
						end
						matches[i] = picked
						picked = nil
						pcall(Sfx.click)
						redraw()
						trySend()
					elseif matches[i] then
						matches[i] = nil
						redraw()
					end
				end)
			end
		end
		values.bearing.Text = `{aim.bearing}°`
		values.height.Text = `{aim.height}°`
		values.zoom.Text = `x{aim.zoom}`
		for id, c in cards do
			local used = false
			for _, s in matches do
				if s == id then
					used = true
				end
			end
			local stroke = c:FindFirstChildOfClass("UIStroke") :: UIStroke
			stroke.Color = if picked == id then GOLDEN elseif used then Color3.fromHex("#43a047") else INK
			stroke.Thickness = if picked == id then 4 else 3
		end
		if finished then
			hint.Text = "A falling star! It came down in the south woods."
		elseif not aimed then
			hint.Text = "Aim with the radios' numbers."
		elseif picked then
			hint.Text = "Now tap its stars in the sky."
		else
			hint.Text = "Tap a sign, then the stars that match it."
		end
	end

	-- A star falls across the view.
	local function fall()
		local ball = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(SKY_PX * 0.85, SKY_PX * 0.1), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = Color3.new(1, 1, 1), Parent = sky }, { Ui.round() })
		Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(90, 4), Rotation = -30, BackgroundColor3 = GOLDEN, Parent = ball }, {
			Ui.corner(2),
			Ui.new("UIGradient", { Transparency = NumberSequence.new(1, 0) }),
		})
		TweenService:Create(ball, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(SKY_PX * 0.1, SKY_PX * 0.95) }):Play()
	end

	if remote then
		reply = remote.OnClientEvent:Connect(function(action: string, _k: string, ok: boolean)
			if action ~= "scope" then
				return
			end
			if ok then
				finished = true
				pcall(Sfx.key)
				redraw()
				fall()
			else
				pcall(Sfx.error)
				matches = {}
				redraw()
				hint.Text = "They don't line up. Try again."
			end
		end)
	end
	local function shut()
		if reply then
			reply:Disconnect()
		end
		close()
	end
	Kit.buttons(face, TH_ - 60, { { text = "Done", go = shut } })
	redraw()
end

-- ---------------------------------------------------------------------------------------------
-- The prompts at the radios and the telescope, and the crater's smoke.

local function anchor(parent: Instance, name: string, x: number, y: number, z: number): Part
	local a = Instance.new("Part")
	a.Name = name
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(1, 1, 1)
	a.Position = Vector3.new(x, y + 3, z)
	a.Parent = parent
	return a
end

local function prompt(parent: BasePart, action: string, object: string): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = Star.NEAR
	p.RequiresLineOfSight = false
	p.Enabled = false
	p.Parent = parent
	return p
end

function StarCircle.start(ctx: any)
	local remotes = ReplicatedStorage:WaitForChild("Cartopia", 30)
	local remote = remotes and remotes:WaitForChild("StarCircle", 30) :: RemoteEvent?
	local folder = Instance.new("Folder")
	folder.Name = "StarCircle"
	folder.Parent = workspace
	local open = false
	local list: { { step: number, prompt: ProximityPrompt } } = {}
	for _, r in Star.RADIOS do
		local i, s = stepFor(Star.tuneKey(r.kind))
		if s then
			local p = prompt(anchor(folder, `Radio_{r.kind}`, s.x, s.y, s.z), "Tune", "Old radio")
			p.Triggered:Connect(function()
				if open then
					return
				end
				open = true
				StarCircle.radio(ctx, r.kind, remote, function()
					open = false
				end)
			end)
			table.insert(list, { step = i, prompt = p })
		end
	end
	local si, ss = stepFor(Star.SCOPE_KEY)
	if ss then
		local p = prompt(anchor(folder, "Telescope", ss.x, ss.y, ss.z), "Look", "Telescope")
		p.Triggered:Connect(function()
			if open then
				return
			end
			if not clock.isNight() then
				local mins = math.max(1, math.ceil(clock.msUntilNight() / 60000))
				ctx.toast(`Too bright for stars. Night falls in {mins} min.`)
				return
			end
			open = true
			StarCircle.telescope(ctx, remote, function()
				open = false
			end)
		end)
		table.insert(list, { step = si, prompt = p })
	end
	-- The crater: smoke and a glow while its car waits there.
	local q = Quests.byId.circle
	local crater = q.steps[#q.steps]
	local smoke: Part? = nil
	local function craterFx(on: boolean)
		if on and not smoke then
			local s = anchor(folder, "CraterFx", crater.x, crater.y, crater.z)
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Color = ColorSequence.new(Color3.fromHex("#8a8f9e"), Color3.fromHex("#c9ccd6"))
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.55), NumberSequenceKeypoint.new(1, 1) })
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 12) })
			e.Lifetime = NumberRange.new(5, 8)
			e.Rate = 3
			e.Speed = NumberRange.new(3, 6)
			e.SpreadAngle = Vector2.new(12, 12)
			e.LightInfluence = 0.6
			e.Parent = s
			local l = Instance.new("PointLight")
			l.Color = Color3.fromHex("#b9a6ff")
			l.Range = 40
			l.Brightness = 2
			l.Shadows = false
			l.Parent = s
			smoke = s
		elseif not on and smoke then
			smoke:Destroy()
			smoke = nil
		end
	end
	local was = stepNow()
	local function update()
		local now = stepNow()
		for _, e in list do
			e.prompt.Enabled = now == e.step
		end
		craterFx(now == #q.steps)
		-- The star falls in the world too, seen from wherever they are.
		if was == si and now == si + 1 then
			StarCircle.fallInWorld(ss, crater)
		end
		was = now
	end
	Players.LocalPlayer:GetAttributeChangedSignal("SideQuests"):Connect(update)
	update()
end

-- A falling star streaking from high over the telescope down to the crater.
function StarCircle.fallInWorld(from: any, to: any)
	local p = Instance.new("Part")
	p.Name = "FallingStar"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(6, 6, 6)
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromHex("#fff3c4")
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 2.5, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -2.5, 0)
	a1.Parent = p
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 1.4
	trail.Color = ColorSequence.new(Color3.fromHex("#fff3c4"), Color3.fromHex("#b9a6ff"))
	trail.Transparency = NumberSequence.new(0, 1)
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Parent = p
	local start = Vector3.new(from.x, from.y + 900, from.z)
	local stop = Vector3.new(to.x, to.y + 2, to.z)
	p.Position = start
	p.Parent = workspace
	local t0 = os.clock()
	local DUR = 4
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = math.min(1, (os.clock() - t0) / DUR)
		local e = t * t
		p.Position = start:Lerp(stop, e) + Vector3.new(0, math.sin(t * math.pi) * 300, 0)
		if t >= 1 then
			conn:Disconnect()
			p.Transparency = 1
			task.delay(1.5, function()
				p:Destroy()
			end)
		end
	end)
end

return StarCircle
