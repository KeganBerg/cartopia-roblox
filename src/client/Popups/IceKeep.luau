--!strict
-- The lost explorers' keepsakes (shared/IceCave.KEEPS; server/IceKeep checks; client/IceCave shows
-- the keepsakes themselves): once the Frozen Vault's chest sends you after them, E (or a tap) by
-- one takes it, and its card shows whose it was, what they left with it, and where the rest are.
-- The vault's carving has an E too while you're looking: it shows how many you have and where the
-- others lie.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cave = require(Shared:WaitForChild("IceCave")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local IceKeep = {}

local W = 560
local ROW = 30

-- Which keepsakes bits ("101000") says are taken.
local function gotOf(bits: any): { boolean }
	local got = {}
	for i = 1, #Cave.KEEPS do
		got[i] = type(bits) == "string" and string.sub(bits, i, i) == "1"
	end
	return got
end

-- The card: k, the keepsake just taken (nil: the carving's, how many and where the rest are).
function IceKeep.card(ctx: any, k: number?, got: { boolean }, done: (() -> ())?)
	local keeps = Cave.KEEPS
	local n, left = 0, {}
	for i, kp in keeps do
		if got[i] then
			n += 1
		else
			table.insert(left, kp)
		end
	end
	local paperH = if k then 112 else 0
	local listH = if #left == 0 then ROW else 28 + #left * ROW
	local H = 64 + (if k then paperH + 14 else 0) + listH + 16 + 60
	local overlay, face = Puzzle.card(ctx, W, H)
	local function close()
		Kit.dismiss(overlay)
		if done then
			done()
		end
	end
	local kp = if k then keeps[k] else nil
	Kit.title(face, if kp then `{kp.icon} {kp.what} ({n} of {#keeps})` else `The carving ({n} of {#keeps} keepsakes)`, 16, 28)
	local y = 64
	if kp then
		local sheet = Ui.new("Frame", {
			Name = "Page",
			Position = UDim2.fromOffset(36, y),
			Size = UDim2.fromOffset(W - 72, paperH),
			Rotation = -1,
			BackgroundColor3 = Color3.fromHex("#efe2c0"),
			Parent = face,
		}, { Ui.corner(10), Ui.stroke(2.5, Puzzle.INK), Ui.gradient("#f6ecd0", "#e2d2a6") })
		local words = Ui.text({
			Text = kp.text,
			TextSize = 22,
			TextScaled = true,
			TextWrapped = true,
			TextColor3 = Color3.fromHex("#2a1d10"),
			Position = UDim2.fromOffset(16, 10),
			Size = UDim2.new(1, -32, 1, -20),
			Parent = sheet,
		})
		words.FontFace = Font.fromEnum(Enum.Font.PermanentMarker)
		Ui.new("UITextSizeConstraint", { MaxTextSize = 24, MinTextSize = 14, Parent = words })
		y += paperH + 14
	end
	if #left == 0 then
		Ui.text({
			Text = "All six! Lay them under the carving in the vault",
			Body = true,
			TextSize = 20,
			TextColor3 = Puzzle.INK,
			Position = UDim2.fromOffset(20, y),
			Size = UDim2.new(1, -40, 0, ROW - 4),
			Parent = face,
		})
	else
		Ui.text({
			Text = if #left == 1 then "One left to find" else `{#left} left to find`,
			TextSize = 20,
			TextColor3 = Puzzle.INK,
			Position = UDim2.fromOffset(20, y),
			Size = UDim2.new(1, -40, 0, 24),
			Parent = face,
		})
		y += 28
		for i, lk in left do
			local row = Ui.new("Frame", {
				Name = `Left{i}`,
				Position = UDim2.fromOffset(28, y + (i - 1) * ROW),
				Size = UDim2.fromOffset(W - 56, ROW - 4),
				BackgroundColor3 = Color3.fromHex("#e6f4fb"),
				Parent = face,
			}, { Ui.corner(8) })
			Ui.text({ Text = lk.icon, TextSize = 18, Position = UDim2.fromOffset(6, 0), Size = UDim2.fromOffset(28, ROW - 4), Parent = row })
			local who = Ui.text({
				Text = `{lk.who}: {lk.hint}`,
				Body = true,
				TextSize = 17,
				TextColor3 = Puzzle.INK,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(40, 0),
				Size = UDim2.new(1, -48, 1, 0),
				Parent = row,
			})
			who.Name = "Hint"
		end
	end
	Kit.buttons(face, H - 60, { { text = "Close", go = close } })
end

function IceKeep.start(ctx: any)
	local remotes = ReplicatedStorage:WaitForChild("Cartopia", 30)
	local remote = remotes and remotes:WaitForChild("IceKeep", 30) :: RemoteEvent?
	local step = 0
	for i, s in Quests.byId.icecave.steps do
		if s.needs == Cave.KEEP_KEY then
			step = i
		end
	end
	if step == 0 then
		return
	end
	local player = Players.LocalPlayer
	local folder = Instance.new("Folder")
	folder.Name = "IceKeeps"
	folder.Parent = workspace
	local function spot(name: string, x: number, y: number, z: number): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.new(1, 1, 1)
		p.CFrame = CFrame.new(x, y, z)
		p.Parent = folder
		return p
	end
	local function prompt(parent: Instance, action: string, object: string, distance: number): ProximityPrompt
		local pr = Instance.new("ProximityPrompt")
		pr.ActionText = action
		pr.ObjectText = object
		pr.KeyboardKeyCode = Enum.KeyCode.E
		pr.GamepadKeyCode = Enum.KeyCode.ButtonX
		pr.HoldDuration = 0
		pr.MaxActivationDistance = distance
		pr.RequiresLineOfSight = false
		pr.Parent = parent
		return pr
	end
	local prompts: { ProximityPrompt } = {}
	for k, kp in Cave.KEEPS do
		local pr = prompt(spot(`Keep{k}`, kp.x, kp.y + 1.5, kp.z), "Take", kp.what, Cave.KEEP_NEAR)
		pr.Triggered:Connect(function()
			if remote then
				remote:FireServer("take", k)
			end
		end)
		prompts[k] = pr
	end
	local open = false
	local function show(k: number?)
		local got = gotOf(player:GetAttribute("IceKeeps"))
		if k then
			-- (The server's word may land before the attribute does.)
			got[k] = true
		end
		open = true
		IceKeep.card(ctx, k, got, function()
			open = false
		end)
	end
	local c = Cave.CARVING
	local look = prompt(spot("Carving", c.x + 6, c.y + 6, c.z), "Look", "The carving", 14)
	look.Triggered:Connect(function()
		if not open then
			pcall(Sfx.click)
			show(nil)
		end
	end)
	if remote then
		remote.OnClientEvent:Connect(function(what: string, k: number, n: number)
			if what ~= "took" then
				return
			end
			pcall(Sfx.key)
			if open then
				local kp = Cave.KEEPS[k]
				ctx.toast(`{kp and kp.icon or ""} {kp and kp.what or ""} ({n} of {#Cave.KEEPS})`)
				return
			end
			show(k)
		end)
	end
	local function update()
		local prog = Quests.decode(player:GetAttribute("SideQuests") :: string?)
		local on = (prog.icecave or 0) == step
		local got = gotOf(player:GetAttribute("IceKeeps"))
		for k, pr in prompts do
			pr.Enabled = on and not got[k]
		end
		look.Enabled = on
	end
	player:GetAttributeChangedSignal("SideQuests"):Connect(update)
	player:GetAttributeChangedSignal("IceKeeps"):Connect(update)
	update()
end

return IceKeep
