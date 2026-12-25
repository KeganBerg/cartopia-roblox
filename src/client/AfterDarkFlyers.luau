--!strict
-- After Dark's flyers (Kegan's approved plan, 2026-12-24: "Neon flyer posters on city walls near
-- each spot"): at each of the meet's three spots, two fly-posting walls on the street by its way in
-- (shared/AfterDark.FLYERS: the drift box's side of the street, at the back of the sidewalk), each
-- pasted with Night Owls flyers in neon ink: AFTER DARK, the owl's eyes, STREET MEET HERE. On the
-- night the meet's at that spot, a glowing TONIGHT sticker goes on each. Built on this client within
-- DRAW studs of a wall, at any hour (they tell you where the meets are).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AD = require(Shared:WaitForChild("AfterDark")) :: any
local Ui = require(script.Parent.Ui) :: any

local Flyers = {}

Flyers.DRAW = 420 -- studs from a wall that it's built
local WALL_W, WALL_H, WALL_D = 13, 7, 1.2
local POSTER_W, POSTER_H = 3.5, 4.7

local player = Players.LocalPlayer

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: string, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(colour)
	p.Material = material
	p.Parent = parent
	return p
end

-- A flyer's face (300 x 400 canvas): navy, a neon frame, AFTER DARK, the owl's eyes, NIGHT OWLS,
-- STREET MEET HERE; `tonight`: the TONIGHT sticker across its corner.
function Flyers.face(gui: Instance, ink: string, tonight: boolean): Frame
	local bg = Ui.new("Frame", { Name = "Flyer", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex(AD.INK), Parent = gui })
	Ui.gradient("#1d2750", "#0a0d1a").Parent = bg
	local frame = Ui.new("Frame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 1, -24), BackgroundTransparency = 1, Parent = bg })
	Ui.corner(18).Parent = frame
	Ui.stroke(6, Color3.fromHex(ink)).Parent = frame
	Ui.text({ Text = "AFTER", TextSize = 74, Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 74), TextColor3 = Color3.fromHex(ink), Stroke = 3, Parent = bg })
	Ui.text({ Text = "DARK", TextSize = 82, Position = UDim2.fromOffset(0, 94), Size = UDim2.new(1, 0, 0, 82), TextColor3 = Ui.WHITE, Stroke = 3, Parent = bg })
	-- The owl's eyes: two amber discs with dark pupils and a glint.
	for _, sd in { -1, 1 } do
		local eye = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, sd * 44, 0, 232), Size = UDim2.fromOffset(70, 70), BackgroundColor3 = Color3.fromHex(AD.AMBER), Parent = bg })
		Ui.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = eye })
		Ui.gradient("#ffd36a", "#f08a00").Parent = eye
		local pupil = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = Color3.fromHex("#0a0d1a"), Parent = eye })
		Ui.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = pupil })
		local glint = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.36, 0.34), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = Ui.WHITE, Parent = pupil })
		Ui.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = glint })
	end
	Ui.text({ Text = AD.CREW, TextSize = 40, Position = UDim2.fromOffset(0, 282), Size = UDim2.new(1, 0, 0, 44), TextColor3 = Color3.fromHex(AD.CYAN), Stroke = 2, Parent = bg })
	Ui.text({ Text = "STREET MEET HERE", TextSize = 28, Body = true, Weight = "heavy", Position = UDim2.fromOffset(0, 330), Size = UDim2.new(1, 0, 0, 32), TextColor3 = Ui.WHITE, Parent = bg })
	local sticker = Ui.new("Frame", { Name = "Tonight", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -62, 0, 54), Size = UDim2.fromOffset(150, 46), Rotation = 18, BackgroundColor3 = Color3.fromHex(AD.PINK), Visible = tonight, Parent = bg })
	Ui.corner(12).Parent = sticker
	Ui.gradient("#ff86e6", "#e1209f").Parent = sticker
	Ui.stroke(3, Ui.WHITE).Parent = sticker
	Ui.text({ Text = "TONIGHT", TextSize = 32, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.WHITE, Stroke = 2, Parent = sticker })
	return bg
end

-- One wall: concrete with a coping and a pink neon tube along its top, three flyers pasted on its
-- street face (a little crooked, taped at the corners). w: { x, y, z, nx, nz } (its foot's middle
-- and the way its face looks).
local INKS = { AD.PINK, AD.CYAN, AD.AMBER }
function Flyers.wall(parent: Instance, w: { number }, seed: number): Model
	local m = Instance.new("Model")
	m.Name = "AfterDarkFlyerWall"
	local base = Vector3.new(w[1], w[2], w[3])
	-- (Its face toward the street: +z of this frame is the face's way.)
	local cf = CFrame.lookAt(base, base - Vector3.new(w[4], 0, w[5]))
	part(m, "FlyerWall", Vector3.new(WALL_W, WALL_H, WALL_D), cf * CFrame.new(0, WALL_H / 2, 0), "#8d877d", Enum.Material.Concrete)
	part(m, "FlyerWallFoot", Vector3.new(WALL_W + 0.4, 0.5, WALL_D + 0.4), cf * CFrame.new(0, 0.25, 0), "#6f6a62", Enum.Material.Concrete)
	part(m, "FlyerWallCap", Vector3.new(WALL_W + 0.5, 0.4, WALL_D + 0.5), cf * CFrame.new(0, WALL_H + 0.2, 0), "#6f6a62", Enum.Material.Concrete)
	-- The neon tube on brackets just under the coping, on the street face.
	local tube = part(m, "FlyerNeon", Vector3.new(WALL_W - 1, 0.18, 0.18), cf * CFrame.new(0, WALL_H - 0.45, WALL_D / 2 + 0.3), AD.PINK, Enum.Material.Neon)
	for _, sd in { -1, 1 } do
		part(m, "FlyerNeonBracket", Vector3.new(0.12, 0.12, 0.35), cf * CFrame.new(sd * (WALL_W / 2 - 1), WALL_H - 0.45, WALL_D / 2 + 0.15), "#2a2f3a", Enum.Material.Metal)
	end
	local glow = Instance.new("PointLight")
	glow.Color = tube.Color
	glow.Range = 6
	glow.Brightness = 0.35
	glow.Shadows = false
	glow.Parent = tube
	-- Concrete piers at the ends, a darker band of street grime along the foot, the form-work
	-- seams of the pour between the flyers.
	for _, sd in { -1, 1 } do
		part(m, "FlyerWallPier", Vector3.new(0.6, WALL_H, WALL_D + 0.3), cf * CFrame.new(sd * (WALL_W / 2 - 0.3), WALL_H / 2, 0), "#827c72", Enum.Material.Concrete)
		part(m, "FlyerWallSeam", Vector3.new(0.08, WALL_H - 1.4, 0.04), cf * CFrame.new(sd * (POSTER_W / 2 + 0.3), WALL_H / 2 + 0.2, WALL_D / 2 + 0.01), "#6f6a62", Enum.Material.Concrete)
	end
	part(m, "FlyerWallGrime", Vector3.new(WALL_W - 1.2, 0.9, 0.04), cf * CFrame.new(0, 0.95, WALL_D / 2 + 0.01), "#6b665e", Enum.Material.Concrete)
	-- A cyan neon tube low along the face too, washing the sidewalk at its foot (the meet's colours).
	local low = part(m, "FlyerNeonLow", Vector3.new(WALL_W - 2, 0.14, 0.14), cf * CFrame.new(0, 0.75, WALL_D / 2 + 0.25), AD.CYAN, Enum.Material.Neon)
	for _, sd in { -1, 1 } do
		part(m, "FlyerNeonBracket", Vector3.new(0.1, 0.1, 0.28), cf * CFrame.new(sd * (WALL_W / 2 - 1.6), 0.75, WALL_D / 2 + 0.12), "#2a2f3a", Enum.Material.Metal)
	end
	local wash = Instance.new("PointLight")
	wash.Color = low.Color
	wash.Range = 5
	wash.Brightness = 0.3
	wash.Shadows = false
	wash.Parent = low
	-- Older flyers under the new ones, torn and faded (the wall's been posted for years).
	local OLD = { "#bfae92", "#8e9fb2", "#b08ba0", "#a9b38c" }
	for k = 1, 4 do
		local u = (k - 2.5) * 2.9 + ((seed + k) % 3 - 1) * 0.3
		local h = 2.2 + ((seed * 3 + k) % 3) * 0.4
		local old = part(m, "FlyerOld", Vector3.new(2.3, h, 0.02), cf * CFrame.new(u, 3.2 + (k % 2) * 0.9, WALL_D / 2 + 0.012) * CFrame.Angles(0, 0, math.rad(((seed + k * 3) % 5 - 2) * 2.5)), OLD[(seed + k) % #OLD + 1], Enum.Material.SmoothPlastic)
		old.Transparency = 0.2
	end
	for k = 1, 3 do
		local u = (k - 2) * (POSTER_W + 0.6)
		local tilt = math.rad(((seed * 7 + k * 5) % 7 - 3) * 1.1)
		local up = 3.4 + ((seed + k) % 3 - 1) * 0.15
		local at = cf * CFrame.new(u, up, WALL_D / 2 + 0.03) * CFrame.Angles(0, 0, tilt)
		local paper = part(m, "Flyer", Vector3.new(POSTER_W, POSTER_H, 0.05), at, AD.INK, Enum.Material.SmoothPlastic)
		local gui = Instance.new("SurfaceGui")
		gui.Name = "FlyerGui"
		gui.Face = Enum.NormalId.Back
		gui.CanvasSize = Vector2.new(300, 400)
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		-- (Neon ink: it glows a little at night, as the meet's signs.)
		gui.LightInfluence = 0.35
		gui.MaxDistance = 200
		gui.Parent = paper
		Flyers.face(gui, INKS[(seed + k) % #INKS + 1], false)
		-- Tape across two corners.
		for _, c in { { -1, 1 }, { 1, 1 } } do
			local tape = part(m, "FlyerTape", Vector3.new(0.9, 0.3, 0.04), at * CFrame.new(c[1] * (POSTER_W / 2 - 0.2), c[2] * (POSTER_H / 2 - 0.1), 0.03) * CFrame.Angles(0, 0, c[1] * math.rad(40)), "#ece6d2", Enum.Material.SmoothPlastic)
			tape.Transparency = 0.15
		end
	end
	m.Parent = parent
	return m
end

-- Shows or hides the TONIGHT stickers on a wall.
local function setTonight(m: Model, on: boolean)
	for _, d in m:GetDescendants() do
		if d:IsA("Frame") and d.Name == "Tonight" then
			d.Visible = on
		end
	end
end

function Flyers.start()
	local folder = Instance.new("Folder")
	folder.Name = "AfterDarkFlyers"
	folder.Parent = workspace
	local built: { [string]: Model } = {}
	local acc = 1
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 1 then
			return
		end
		acc = 0
		local ok, err = pcall(function()
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local cam = workspace.CurrentCamera
			local eye = if root then root.Position elseif cam then cam.CFrame.Position else nil
			local open, tonight = (require(script.Parent.AfterDark) :: any).state()
			for _, spot in AD.SPOTS do
				for k, w in AD.flyers(spot) do
					local key = `{spot.id}:{k}`
					local near = eye ~= nil and (Vector2.new(eye.X, eye.Z) - Vector2.new(w[1], w[3])).Magnitude < Flyers.DRAW
					local m = built[key]
					if near and not m then
						m = Flyers.wall(folder, w, k + #spot.id)
						built[key] = m
					elseif not near and m then
						m:Destroy()
						built[key] = nil
						m = nil
					end
					if m then
						setTonight(m, open and tonight == spot)
					end
				end
			end
		end)
		if not ok then
			warn("AfterDark flyers:", err)
		end
	end)
end

return Flyers
