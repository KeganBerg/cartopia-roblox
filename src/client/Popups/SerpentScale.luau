--!strict
-- The balance in the Temple of the Stone Serpent's second room (shared/Serpent; server/Serpent weighs):
-- nine stones, one as heavy as the golden idol, three weighings to find it. Tap a stone and it goes in
-- the lighter-loaded pan; tap it there and it comes back out. What each weighing showed stays down the
-- side. client/SerpentTraps opens this and moves the real stones to match (SerpentScale.open).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Serpent = require(Shared:WaitForChild("Serpent")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local SerpentScale = {}

local W, H = 640, 500
local INK = Puzzle.INK
local STONE = 52
local BRONZE = Color3.fromHex("#8a6a34")

local saved: any = nil
local showing = false

export type Weighed = { left: { number }, right: { number }, lean: number }
-- (Kept till the stones are shuffled, so shutting the card loses nothing.)
local history: { Weighed } = {}
local left3 = Serpent.WEIGHINGS

local function stone(parent: Instance, k: number, x: number, y: number, size: number, go: (() -> ())?): GuiObject
	local b = Ui.new(if go then "TextButton" else "Frame", { Name = `Stone{k}`, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.new(1, 1, 1), Parent = parent }, { Ui.round(), Ui.stroke(if size > 30 then 2.5 else 1.5, INK), Ui.gradient("#b9b4a2", "#7f7a69") })
	if go then
		local t = b :: TextButton
		t.Text = ""
		t.AutoButtonColor = false
		t.Activated:Connect(go)
	end
	Ui.text({ Text = tostring(k), TextSize = math.floor(size * 0.56), Size = UDim2.fromScale(1, 1), Stroke = if size > 30 then 2 else 1.2, Parent = b })
	return b :: GuiObject
end

-- (list, tries: for previews, with remote nil. load: told each stone's pan as it changes.)
function SerpentScale.scale(ctx: any, remote: RemoteEvent?, load: (({ [number]: number }) -> ())?, preview: any?, done: (() -> ())?)
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "The Balance", 14, 30)
	Ui.text({ Text = "One stone weighs as much as the idol. Find it!", Body = true, TextSize = 20, TextColor3 = INK, Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 26), Parent = face })
	local list: { Weighed } = if preview then preview.history else history
	local tries = if preview then preview.tries else left3
	local sides: { [number]: number } = if preview then table.clone(preview.sides) else {}
	local closed, waiting = false, false
	local reply: RBXScriptConnection? = nil
	local function close()
		if closed then
			return
		end
		closed = true
		if reply then
			reply:Disconnect()
		end
		Kit.dismiss(overlay)
		if done then
			done()
		end
	end
	-- The balance itself: a post, a beam that leans, a pan under each end.
	local MX, MY, ARM = 218, 112, 116
	Ui.new("Frame", { Name = "Post", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(MX, MY), Size = UDim2.fromOffset(14, 172), BackgroundColor3 = BRONZE, Parent = face }, { Ui.corner(6), Ui.stroke(2, INK) })
	Ui.new("Frame", { Name = "Foot", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(MX, MY + 164), Size = UDim2.fromOffset(110, 16), BackgroundColor3 = BRONZE, Parent = face }, { Ui.corner(8), Ui.stroke(2, INK) })
	local beam = Ui.new("Frame", { Name = "Beam", ZIndex = 2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(MX, MY + 6), Size = UDim2.fromOffset(ARM * 2 + 14, 14), BackgroundColor3 = Color3.fromHex("#c79a3e"), Parent = face }, { Ui.corner(7), Ui.stroke(2, INK) })
	Ui.new("Frame", { Name = "Pivot", ZIndex = 3, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(MX, MY + 6), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Color3.fromHex("#4f9a76"), Parent = face }, { Ui.round(), Ui.stroke(2.5, INK) })
	local pans: { [number]: Frame } = {}
	for _, s in { -1, 1 } do
		local pan = Ui.new("Frame", { Name = if s < 0 then "LeftPan" else "RightPan", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(MX + s * ARM, MY + 10), Size = UDim2.fromOffset(176, 150), Parent = face })
		for _, e in { -1, 1 } do
			-- (Its chains, from the beam's end out to the pan's rim.)
			local dx, dy = e * 80, 118
			Ui.new("Frame", { Name = "Chain", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, dx / 2, 0, dy / 2), Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), 3), Rotation = math.deg(math.atan2(dy, dx)), BackgroundColor3 = BRONZE, BorderSizePixel = 0, Parent = pan })
		end
		Ui.new("Frame", { Name = "Dish", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 116), Size = UDim2.fromOffset(172, 18), BackgroundColor3 = Color3.fromHex("#c79a3e"), Parent = pan }, { Ui.corner(9), Ui.stroke(2.5, INK) })
		Ui.new("Frame", { Name = "Load", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 118), ZIndex = 3, Parent = pan })
		pans[s] = pan :: Frame
	end
	-- What's been weighed.
	local board = Ui.new("Frame", { Name = "Weighings", Position = UDim2.fromOffset(446, 96), Size = UDim2.fromOffset(170, 200), BackgroundColor3 = Color3.fromHex("#e9dcbc"), Parent = face }, { Ui.corner(14), Ui.stroke(2.5, INK) })
	local log = Ui.new("Frame", { Name = "Rows", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = board })
	local tray = Ui.new("Frame", { Name = "Tray", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 316), Size = UDim2.new(1, 0, 0, 62), Parent = face })
	local line = Ui.text({ Name = "Line", Text = "", Body = true, TextSize = 20, TextColor3 = INK, Position = UDim2.fromOffset(20, 388), Size = UDim2.new(1, -40, 0, 26), Parent = face })

	local function count(s: number): number
		local n = 0
		for _, q in sides do
			n += if q == s then 1 else 0
		end
		return n
	end
	local function lean(k: number, quick: boolean?)
		local info = TweenInfo.new(if quick then 0.25 else 0.8, if quick then Enum.EasingStyle.Quad else Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		local function to(o: Instance, props: any)
			if remote or not preview then
				TweenService:Create(o, info, props):Play()
			else
				for key, v in props do
					(o :: any)[key] = v
				end
			end
		end
		to(beam, { Rotation = k * 7 })
		for _, s in { -1, 1 } do
			to(pans[s], { Position = UDim2.fromOffset(MX + s * ARM, MY + 10 + s * k * 14) })
		end
	end
	local draw: () -> ()
	local function changed()
		lean(0, true)
		if load then
			load(sides)
		end
		draw()
	end
	draw = function()
		tray:ClearAllChildren()
		log:ClearAllChildren()
		for _, s in { -1, 1 } do
			local holder = pans[s]:FindFirstChild("Load") :: Frame
			holder:ClearAllChildren()
			local n, total = 0, count(s)
			local size = 38
			for k = 1, Serpent.STONES do
				if sides[k] == s then
					local row, col = n // 4, n % 4
					local inRow = math.min(4, total - row * 4)
					stone(holder, k, 88 - inRow * (size + 3) / 2 + col * (size + 3), 78 - row * (size + 1), size, function()
						if not waiting then
							pcall(Sfx.click)
							sides[k] = nil :: any
							changed()
						end
					end)
					n += 1
				end
			end
		end
		local gap = 12
		local x0 = (W - (STONE * 9 + gap * 8)) / 2
		for k = 1, Serpent.STONES do
			if not sides[k] then
				stone(tray, k, x0 + (k - 1) * (STONE + gap), 4, STONE, function()
					if not waiting then
						pcall(Sfx.click)
						sides[k] = if count(-1) <= count(1) then -1 else 1
						changed()
					end
				end)
			else
				Ui.new("Frame", { Name = "Gone", Position = UDim2.fromOffset(x0 + (k - 1) * (STONE + gap), 4), Size = UDim2.fromOffset(STONE, STONE), BackgroundColor3 = Color3.fromHex("#d8c9a4"), Parent = tray }, { Ui.round(), Ui.stroke(2, Color3.fromHex("#b5a47c")) })
			end
		end
		Ui.text({ Text = "Weighed so far", Body = true, TextSize = 18, TextColor3 = INK, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 22), Parent = log })
		for i = 1, Serpent.WEIGHINGS do
			local q = list[i]
			local y = 38 + (i - 1) * 53
			local row = Ui.new("Frame", { Name = `Row{i}`, Position = UDim2.fromOffset(10, y), Size = UDim2.new(1, -20, 0, 46), BackgroundColor3 = if q then Color3.fromHex("#fff8e4") else Color3.fromHex("#dccca3"), Parent = log }, { Ui.corner(10), Ui.stroke(1.5, Color3.fromHex("#b5a47c")) })
			if q then
				-- (The side that sank sits lower; level, they're level.)
				for _, e in { { q.left, 0, -q.lean }, { q.right, 0.56, q.lean } } do
					Ui.text({ Text = table.concat(e[1] :: any, " "), TextSize = if #q.left > 3 then 15 else 20, TextColor3 = INK, Stroke = 0, Position = UDim2.new(e[2] :: number, 0, 0, 9 + (e[3] :: number) * 7), Size = UDim2.new(0.44, 0, 0, 28), Parent = row })
				end
				Ui.text({ Text = if q.lean == 0 then "=" elseif q.lean < 0 then ">" else "<", TextSize = 22, TextColor3 = Color3.fromHex("#2e7d57"), Stroke = 0, Position = UDim2.fromScale(0.42, 0), Size = UDim2.fromScale(0.16, 1), Parent = row })
			end
		end
		if line.Text == "" or string.find(line.Text, "Tap") or string.find(line.Text, "same") or string.find(line.Text, "Ready") then
			local a, b = count(-1), count(1)
			line.Text = if a + b == 0 then "Tap stones to put them in the pans" elseif a ~= b then "Put the same number in each pan" else "Ready to weigh!"
		end
	end
	local function weigh()
		local a: { number }, b: { number } = {}, {}
		for k = 1, Serpent.STONES do
			if sides[k] then
				table.insert(if sides[k] < 0 then a else b, k)
			end
		end
		line.Text = ""
		if #a == 0 or #a ~= #b then
			line.Text = "Put the same number in each pan"
			pcall(Sfx.error)
		elseif tries <= 0 then
			line.Text = "No weighings left. Carry your best guess to the idol!"
			pcall(Sfx.error)
		elseif remote and not waiting then
			waiting = true
			remote:FireServer("weigh", `{table.concat(a)}|{table.concat(b)}`)
			task.delay(2, function()
				waiting = false
			end)
		end
	end
	if remote then
		reply = remote.OnClientEvent:Connect(function(action: string, arg: string, result: string)
			if action ~= "weigh" then
				return
			end
			waiting = false
			if result == "none" then
				tries, left3 = 0, 0
				line.Text = "No weighings left. Carry your best guess to the idol!"
				return
			end
			local parts = string.split(result, ",")
			local k = tonumber(parts[1]) or 0
			tries = tonumber(parts[2]) or 0
			left3 = tries
			local halves = string.split(arg, "|")
			table.insert(list, { left = Serpent.stones(halves[1]) or {}, right = Serpent.stones(halves[2]) or {}, lean = k })
			lean(k)
			pcall(Sfx.step)
			line.Text = (if k == 0 then "Level! " elseif k < 0 then "The left side sinks. " else "The right side sinks. ")
				.. (if tries == 0 then "Now carry the heavy one to the idol!" elseif tries == 1 then "One weighing left" else `{tries} weighings left`)
			draw()
		end)
	end
	Kit.buttons(face, H - 66, { { text = "Weigh", kind = "green", go = weigh }, { text = "Close", kind = "grey", go = close } }, 48)
	draw()
	if preview then
		line.Text = preview.line or line.Text
		lean(preview.lean or 0)
	end
end

-- The stones have been shuffled: nothing weighed yet.
function SerpentScale.reset()
	table.clear(history)
	left3 = Serpent.WEIGHINGS
end

function SerpentScale.open(remote: RemoteEvent?, load: (({ [number]: number }) -> ())?)
	if not saved or showing then
		return
	end
	showing = true
	if load then
		load({})
	end
	SerpentScale.scale(saved, remote, load, nil, function()
		showing = false
	end)
end

function SerpentScale.start(ctx: any)
	saved = ctx
end

return SerpentScale
