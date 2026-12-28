--!strict
-- Gus's lost log (shared/Sewer.logPages; server/SewerLog checks): once Rat Joe's vault is open
-- and Gus's note sends you after them, his eight torn pages show pinned round the maze, each with a
-- faint warm glow. E (or a tap) by one takes it; its words show on a card with how many you have.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Sewer = require(Shared:WaitForChild("Sewer")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local SewerLog = {}

local W, H = 540, 330

-- The card for a page just taken (n: how many they have now).
function SewerLog.card(ctx: any, k: number, n: number, done: (() -> ())?)
	local pages = Sewer.LOST
	local overlay, face = Puzzle.card(ctx, W, H)
	local function close()
		Kit.dismiss(overlay)
		if done then
			done()
		end
	end
	Kit.title(face, `📜 Gus's page ({n} of {#pages})`, 16, 28)
	local sheet = Ui.new("Frame", {
		Name = "Page",
		Position = UDim2.fromOffset(40, 64),
		Size = UDim2.fromOffset(W - 80, 170),
		Rotation = -1.2,
		BackgroundColor3 = Ui.WHITE,
		Parent = face,
	}, { Ui.corner(10), Ui.stroke(2.5, Puzzle.INK), Ui.gradient("#ffffff", "#dfe9f6") })
	local words = Ui.text({
		Text = pages[k] or "",
		TextSize = 24,
		TextScaled = true,
		TextWrapped = true,
		TextColor3 = Color3.fromHex("#2a1d10"),
		Position = UDim2.fromOffset(18, 12),
		Size = UDim2.new(1, -36, 1, -24),
		Parent = sheet,
	})
	words.FontFace = Font.fromEnum(Enum.Font.PermanentMarker)
	Ui.new("UITextSizeConstraint", { MaxTextSize = 26, MinTextSize = 14, Parent = words })
	local left = #pages - n
	Ui.text({
		Text = if left == 0 then "All eight! Back to the lift" else if left == 1 then "One page left in the maze" else `{left} pages left in the maze`,
		Body = true,
		TextSize = 19,
		TextColor3 = Puzzle.INK,
		Position = UDim2.fromOffset(20, 242),
		Size = UDim2.new(1, -40, 0, 24),
		Parent = face,
	})
	Kit.buttons(face, H - 60, { { text = "Close", go = close } })
end

function SewerLog.start(ctx: any)
	local remotes = ReplicatedStorage:WaitForChild("Cartopia", 30)
	local remote = remotes and remotes:WaitForChild("SewerLog", 30) :: RemoteEvent?
	local q = Quests.byId.sewer
	local step = 0
	for i, s in q.steps do
		if s.needs == Sewer.LOG_KEY then
			step = i
		end
	end
	if step == 0 then
		return
	end
	local player = Players.LocalPlayer
	local folder = Instance.new("Folder")
	folder.Name = "GusPages"
	folder.Parent = workspace
	type Shown = { paper: BasePart, pin: BasePart, prompt: ProximityPrompt }
	local shown: { Shown } = {}
	for k, pg in Sewer.logPages() do
		local p = pg.page
		local paper = Instance.new("Part")
		paper.Name = `GusPage{k}`
		paper.Anchored = true
		paper.CanCollide = false
		paper.CanQuery = false
		paper.CanTouch = false
		paper.CastShadow = false
		paper.Size = Vector3.new(p.w, p.h, p.d)
		paper.CFrame = CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
		paper.Color = Color3.fromHex(p.c)
		paper.Material = Enum.Material.Fabric
		local gui = Instance.new("SurfaceGui")
		gui.Face = (Enum.NormalId :: any)[p.textFace or "Back"]
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.6
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(0.92, 0.9)
		label.Position = UDim2.fromScale(0.04, 0.05)
		label.Text = pg.text
		label.TextScaled = true
		label.TextWrapped = true
		label.TextColor3 = Color3.fromHex("#2a1d10")
		label.FontFace = Font.fromEnum(Enum.Font.PermanentMarker)
		SignText.mark(label)
		label.Parent = gui
		gui.Parent = paper
		-- (A faint warm glow, so a page catches the eye down a dark tunnel.)
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromHex("#ffd27a")
		glow.Range = 9
		glow.Brightness = 0.7
		glow.Shadows = false
		glow.Parent = paper
		paper.Parent = folder
		local q2 = pg.pin
		local pin = Instance.new("Part")
		pin.Name = "Pin"
		pin.Shape = Enum.PartType.Ball
		pin.Anchored = true
		pin.CanCollide = false
		pin.CanQuery = false
		pin.CanTouch = false
		pin.Size = Vector3.new(q2.w, q2.h, q2.d)
		pin.CFrame = CFrame.new(q2.x, q2.y, q2.z)
		pin.Color = Color3.fromHex(q2.c)
		pin.Material = Enum.Material.SmoothPlastic
		pin.Parent = folder
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Take the page"
		prompt.ObjectText = "Gus's log"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = Sewer.LOG_NEAR
		prompt.RequiresLineOfSight = false
		prompt.Parent = paper
		prompt.Triggered:Connect(function()
			if remote then
				remote:FireServer("take", k)
			end
		end)
		table.insert(shown, { paper = paper, pin = pin, prompt = prompt })
	end
	local open = false
	if remote then
		remote.OnClientEvent:Connect(function(what: string, k: number, n: number)
			if what ~= "took" then
				return
			end
			pcall(Sfx.click)
			if open then
				ctx.toast(`📜 Gus's page ({n} of {#Sewer.LOST})`)
				return
			end
			open = true
			SewerLog.card(ctx, k, n, function()
				open = false
			end)
		end)
	end
	local function update()
		local prog = Quests.decode(player:GetAttribute("SideQuests") :: string?)
		local on = (prog.sewer or 0) == step
		local bits = player:GetAttribute("SewerLogs")
		for k, sh in shown do
			local got = type(bits) == "string" and string.sub(bits, k, k) == "1"
			local show = on and not got
			sh.paper.Transparency = if show then 0 else 1
			sh.pin.Transparency = sh.paper.Transparency
			local gui = sh.paper:FindFirstChildOfClass("SurfaceGui")
			if gui then
				gui.Enabled = show
			end
			local light = sh.paper:FindFirstChildOfClass("PointLight")
			if light then
				light.Enabled = show
			end
			sh.prompt.Enabled = show
		end
	end
	player:GetAttributeChangedSignal("SideQuests"):Connect(update)
	player:GetAttributeChangedSignal("SewerLogs"):Connect(update)
	update()
end

return SewerLog
