--!strict
-- Picking a plot in the shared world (server/World): a new arrival sees the whole map from above,
-- with a Claim button over every free plot and the names of the towns already built, and a banner
-- with "Nearest free plot". Claiming builds their town there and the view drops down over it.
--
-- Shown while the player's NeedsPlot attribute is set (the server sets it when they join).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local TownCamera = require(script.Parent.Parent.TownCamera)

local Claim = {}

function Claim.start(ctx: any)
	local me = Players.LocalPlayer
	local shown: { Instance } = {}
	local busy = false

	local function clear()
		for _, inst in shown do
			inst:Destroy()
		end
		shown = {}
		pcall(function()
			RunService:Set3dRenderingEnabled(true)
		end)
	end

	local note: TextLabel? = nil -- the banner's second line
	local NOTE = "Your neighbours can drive over to see it"

	local function claim(i: number?)
		if busy then
			return
		end
		busy = true
		-- In a server that's only just started the town waits for its 3D shapes (server claim):
		-- the banner counts them in meanwhile.
		local waiting = true
		task.spawn(function()
			while waiting and workspace:GetAttribute("ShapesReady") ~= true do
				local total = workspace:GetAttribute("ShapesTotal") :: number?
				local done = workspace:GetAttribute("ShapesLoaded") :: number?
				local label = note
				if label and total and done and total > 0 then
					label.Text = `Building your town… {math.floor(100 * done / total)}%`
				end
				task.wait(0.2)
			end
		end)
		local ok = Remote.social("claim", i)
		waiting = false
		local label = note
		if label then
			label.Text = NOTE
		end
		busy = false
		if ok then
			clear()
			TownCamera.setOverview(false)
			ctx.toast("Welcome to your plot! Your town is built.")
		end
	end

	-- The map: a flat picture of the shared world drawn in the screen itself, not the 3D world
	-- seen from far above. From that far back (thousands of studs) Roblox stops drawing the world
	-- on slower devices, which left the screen black but for the Claim buttons; the 3D world is
	-- switched off meanwhile, so the picker costs next to nothing to draw.
	local MEADOW = Color3.fromHex("#8c9a43")
	local LAWN = Color3.fromHex("#a9b552")
	local TAKEN = Color3.fromHex("#c9b98f")
	local ASPHALT = Color3.fromHex("#8a9097")
	local function threeD(on: boolean)
		pcall(function()
			RunService:Set3dRenderingEnabled(on)
		end)
	end

	local function draw()
		clear()
		local world = workspace:FindFirstChild("World")
		local plots = world and world:FindFirstChild("Plots")
		if not plots then
			return
		end
		local pitch = (world :: Instance):GetAttribute("Pitch")
		local rings = (world :: Instance):GetAttribute("Rings")
		if type(pitch) ~= "number" or type(rings) ~= "number" then
			pitch, rings = 1400, 2
		end
		local span = (2 * rings + 1) * pitch
		local hudGui = ctx.gui :: any
		local gui = Ui.new("ScreenGui", {
			Name = "PlotMap",
			IgnoreGuiInset = true,
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = (if hudGui and hudGui:IsA("ScreenGui") then hudGui.DisplayOrder else 0) - 1,
			Parent = me:WaitForChild("PlayerGui"),
		}) :: ScreenGui
		table.insert(shown, gui)
		Ui.new("Frame", { Name = "Ground", BorderSizePixel = 0, BackgroundColor3 = MEADOW, Size = UDim2.fromScale(1, 1), Parent = gui }, {
			Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromHex("#9aa94e"), Color3.fromHex("#7d8a3b")) }),
		})
		-- Square, between the HUD along the top and the banner along the bottom.
		local cam = workspace.CurrentCamera
		local view = if cam then cam.ViewportSize else gui.AbsoluteSize
		-- (The HUD is drawn at 1280x800 and shrunk to fit, as Hud does, to no less than 0.55.)
		local hudScale = math.clamp(math.min(view.X / 1280, view.Y / 800), 0.55, 1)
		local top, bottom = 100 * hudScale, 92 * hudScale
		local side = math.max(120, math.min(view.X - 40, view.Y - top - bottom - 8))
		local board = Ui.new("Frame", {
			Name = "Board",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(view.X / 2, top + (view.Y - top - bottom - side) / 2),
			Size = UDim2.fromOffset(side, side),
			BackgroundTransparency = 1,
			Parent = gui,
		})
		local k = side / span
		-- World x and z (studs) to the board's pixels.
		local function at(x: number, z: number): UDim2
			return UDim2.fromOffset((x + span / 2) * k, (z + span / 2) * k)
		end
		local function rect(name: string, x: number, z: number, sx: number, sz: number, color: Color3, radius: number?, z0: number?): Frame
			local f = Ui.new("Frame", {
				Name = name,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = at(x, z),
				Size = UDim2.fromOffset(math.max(2, sx * k), math.max(2, sz * k)),
				BorderSizePixel = 0,
				BackgroundColor3 = color,
				ZIndex = z0 or 1,
				Parent = board,
			})
			if radius then
				Ui.corner(radius).Parent = f
			end
			return f
		end
		-- The roads along every gap between plots, as server/World lays them.
		local roadW = math.max(4, 44 * k * 2.5)
		for r = -rings, rings + 1 do
			local line = (r - 0.5) * pitch
			rect("RoadX", 0, line, span, roadW / k, ASPHALT, nil, 2)
			rect("RoadZ", line, 0, roadW / k, span, ASPHALT, nil, 2)
		end
		-- The hub in the middle.
		local hub = rect("Hub", 0, 0, 520, 520, Color3.fromHex("#d6d2c8"), 6, 3)
		Ui.text({ Text = "🚗", TextSize = math.clamp(math.floor(side / 22), 14, 30), Size = UDim2.fromScale(1, 1), Parent = hub, ZIndex = 4 })
		for _, m in plots:GetChildren() do
			local i = m:GetAttribute("Index")
			local origin = m:GetAttribute("Origin")
			if type(i) ~= "number" or typeof(origin) ~= "Vector3" then
				continue
			end
			local free = m:GetAttribute("Free") == true
			local o = origin :: Vector3
			local lot = rect(`Plot{i}`, o.X, o.Z, 1120, 1120, if free then LAWN else TAKEN, 8, 3)
			Ui.stroke(2, Color3.fromHex("#5f6b2a"), 0.4).Parent = lot
			-- On a small screen the labels shrink with the plots so neighbours don't overlap.
			local fit = math.clamp(1120 * k / 140, 0.3, 1)
			if free then
				-- The whole plot takes the tap too, which on a phone is bigger than its button.
				local tap = Ui.new("TextButton", { Name = "Tap", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = lot })
				tap.Activated:Connect(function()
					claim(i)
				end)
			end
			local label
			if free then
				label = Ui.buy({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(120, 40), ZIndex = 5, Parent = lot }, "🏡 Claim", "green", function()
					claim(i)
				end, 17)
			else
				local name = tostring(m:GetAttribute("OwnerName") or "Taken")
				local pill, face = Ui.pill({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(140, 30), ZIndex = 5, Parent = lot })
				Ui.text({ Text = `🏠 {name}`, TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.fromScale(1, 1), Parent = face })
				label = pill
			end
			if fit < 1 then
				Ui.new("UIScale", { Scale = fit, Parent = label })
			end
		end
		threeD(false)
		-- The banner along the bottom (like the visit banner).
		local shadow, face = Ui.shadowed({ Name = "ClaimBanner", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(560, 64), Parent = ctx.gui }, { radius = 18, stroke = 3, drop = 5, dark = 0.3, color = Ui.SHEET })
		table.insert(shown, shadow)
		Ui.text({ Text = "Pick a plot for your town", TextSize = 19, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(320, 24), Parent = face })
		note = Ui.text({ Text = NOTE, Body = true, TextSize = 13, TextColor3 = Color3.fromHex("#607d8b"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 33), Size = UDim2.fromOffset(320, 18), Parent = face })
		Ui.buy({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, -1), Size = UDim2.fromOffset(190, 40), Parent = face }, "🏡 Nearest free plot", "green", function()
			claim(nil)
		end, 16)
	end

	local function update()
		if me:GetAttribute("NeedsPlot") == true then
			TownCamera.setOverview(true)
			draw()
		elseif #shown > 0 then
			clear()
			TownCamera.setOverview(false)
		end
	end
	me:GetAttributeChangedSignal("NeedsPlot"):Connect(update)
	-- A turned phone or resized window lays the map out again.
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			if #shown > 0 and me:GetAttribute("NeedsPlot") == true then
				draw()
			end
		end)
	end
	-- Others claiming while you look: their plots turn into town names.
	local plots = workspace:FindFirstChild("World") and (workspace :: any).World:FindFirstChild("Plots")
	if plots then
		for _, m in plots:GetChildren() do
			m:GetAttributeChangedSignal("Free"):Connect(function()
				if me:GetAttribute("NeedsPlot") == true then
					draw()
				end
			end)
		end
	end
	update()
end

return Claim
