--!strict
-- A small "Loading" pill with a turning ring at the bottom middle of the screen while the world
-- round the player is still being built on a new server: the countryside's Terrain near them
-- (server/Landscape sets the player's LandNear once nothing is left to build within 900 studs, and
-- the Landscape folder's TerrainSeconds once all of it is in) and the far land past it
-- (client/Horizon.drawn: its first copy, not the sharp one, which can take another minute). So the empty view for those first seconds reads as loading, not broken.
-- It fades out once the land is in, and gives up after GIVE_UP seconds whatever happens. It hides
-- while any other card on screen (a menu, a pop-up, the plot picker) overlaps its spot.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Ui)
local Horizon = require(script.Parent.Horizon) :: any

local LandHint = {}

local GIVE_UP = 90 -- seconds after joining
local SHOW_AFTER = 1.5 -- seconds of missing land before it shows (no flash on a ready server)
local BOTTOM = 104 -- above the HUD's bottom bar, phone and laptop

local function root(): Instance?
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

-- How long the far land may keep the pill up once the ground round the player is in: the game is
-- playable without it, and its meshes can take minutes to arrive on a slow connection.
local FAR_WAIT = 20

-- Is the land round this player in? (`waited`: seconds since joining.)
local function landIn(waited: number): boolean
	local world = workspace:FindFirstChild("World")
	local folder = world and world:FindFirstChild("Landscape")
	local terrain = (folder and folder:GetAttribute("TerrainSeconds") ~= nil) or Players.LocalPlayer:GetAttribute("LandNear") == true
	return terrain and (Horizon.drawn == true or waited >= FAR_WAIT)
end

-- The pill: navy, a soft white ring turning (a gradient arc, no hard ends) and the word.
local function build(parent: Instance): (Frame, () -> ())
	local text = "Loading"
	local size = 18
	local okW, measured = pcall(Ui.textWidth, text, size)
	local textW = if okW and type(measured) == "number" then math.ceil(measured) else 80
	local w, h = 16 + 22 + 10 + textW + 18, 42
	local shadow, face = Ui.pill({
		Name = "LandHint",
		ZIndex = 40,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -BOTTOM),
		Size = UDim2.fromOffset(w, h),
		Active = false,
		Parent = parent,
	}, h / 2)
	local ring = Ui.new("Frame", {
		Name = "Ring",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 16, 0.5, 0),
		Size = UDim2.fromOffset(22, 22),
		ZIndex = face.ZIndex + 1,
		Parent = face,
	}, { Ui.round() })
	local stroke = Ui.new("UIStroke", { Thickness = 3, Color = Ui.WHITE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = ring })
	-- Fades from clear to solid round the ring, so it reads as a turning comet with a soft tail.
	local fade = Ui.new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.55, 0.85),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Parent = stroke,
	})
	Ui.text({
		Text = text,
		TextSize = size,
		TextXAlignment = Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 16 + 22 + 10, 0.5, 1),
		Size = UDim2.fromOffset(textW + 4, h - 8),
		Shadow = 2,
		ZIndex = face.ZIndex + 1,
		Parent = face,
	})
	local spin = RunService.RenderStepped:Connect(function(dt)
		fade.Rotation = (fade.Rotation + dt * 300) % 360
	end)
	return shadow, function()
		spin:Disconnect()
	end
end

-- Fades every part of the pill out, then removes it.
local function fadeOut(pill: Frame, stop: () -> ())
	local info = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, d in pill:GetDescendants() do
		if d:IsA("TextLabel") then
			TweenService:Create(d, info, { TextTransparency = 1 }):Play()
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, info, { Transparency = 1 }):Play()
		elseif d:IsA("GuiObject") and d.BackgroundTransparency < 1 then
			TweenService:Create(d, info, { BackgroundTransparency = 1 }):Play()
		end
	end
	if pill.BackgroundTransparency < 1 then
		TweenService:Create(pill, info, { BackgroundTransparency = 1 }):Play()
	end
	task.delay(0.5, function()
		stop()
		pill:Destroy()
	end)
end

-- Does anything else on screen cover the pill's spot? (A menu, a pop-up, the plot picker, a
-- toast...) Walks every shown ScreenGui, skipping hidden branches and see-through frames, and asks
-- whether any drawn box overlaps the pill. The pill never sits on top of another card.
local function covered(pill: Frame): boolean
	local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then
		return false
	end
	local p0, ps = pill.AbsolutePosition, pill.AbsoluteSize
	local x0, y0, x1, y1 = p0.X - 6, p0.Y - 6, p0.X + ps.X + 6, p0.Y + ps.Y + 6
	local function drawn(g: GuiObject): boolean
		if g.BackgroundTransparency < 1 then
			return true
		end
		if (g:IsA("TextLabel") or g:IsA("TextButton")) and (g :: any).Text ~= "" and (g :: any).TextTransparency < 1 then
			return true
		end
		if (g:IsA("ImageLabel") or g:IsA("ImageButton")) and (g :: any).Image ~= "" and (g :: any).ImageTransparency < 1 then
			return true
		end
		return false
	end
	local function walk(node: Instance): boolean
		for _, c in node:GetChildren() do
			if c == pill then
				continue
			end
			if c:IsA("GuiObject") then
				if not c.Visible then
					continue
				end
				if drawn(c) then
					local a, z = c.AbsolutePosition, c.AbsoluteSize
					if z.X > 0 and z.Y > 0 and a.X < x1 and a.X + z.X > x0 and a.Y < y1 and a.Y + z.Y > y0 then
						return true
					end
				end
			elseif c:IsA("LayerCollector") then
				-- (World-space boards and signs aren't on the screen.)
				if not (c :: any).Enabled or c:IsA("BillboardGui") or c:IsA("SurfaceGui") then
					continue
				end
			elseif c:IsA("UIBase") then
				continue
			end
			if walk(c) then
				return true
			end
		end
		return false
	end
	return walk(pg)
end

function LandHint.start()
	local pill: Frame? = nil
	local stop: (() -> ())? = nil
	local finished = false
	-- Whatever happens to the check below, the pill is gone a little after GIVE_UP (it stayed on
	-- screen for good in the live game, 2026-12-18).
	task.delay(GIVE_UP + 2, function()
		finished = true
		local p, s = pill, stop
		pill, stop = nil, nil
		if p and p.Parent then
			pcall(fadeOut, p, s or function() end)
		elseif s then
			pcall(s)
		end
	end)
	task.spawn(function()
		local started = os.clock()
		local missing = 0
		while not finished and os.clock() - started < GIVE_UP do
			-- One step at a time under pcall: an error mid-check used to end this loop with the
			-- pill still up, so it stayed on screen for the rest of the visit.
			local ok, done = pcall(function(): boolean
				if landIn(os.clock() - started) then
					return true
				end
				missing += 0.25
				if not pill and missing >= SHOW_AFTER then
					local parent = root()
					if parent then
						pill, stop = build(parent)
					end
				end
				if pill then
					-- Out of the way of any card on screen; back once the spot is clear.
					pill.Visible = not covered(pill)
				end
				return false
			end)
			if not ok then
				warn(`[Cartopia] Loading pill: {done}`)
				break
			end
			if done then
				break
			end
			task.wait(0.25)
		end
		finished = true
		local p, s = pill, stop
		pill, stop = nil, nil
		if p and s then
			fadeOut(p, s)
		end
	end)
end

return LandHint
