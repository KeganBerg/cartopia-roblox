--!strict
-- The podium after a top-3 finish in a lap race (client/LapRun calls it before the result card;
-- Kegan's pick, 2026-12-23, from the "make race tracks feel alive" plan). The camera cuts to the
-- track's own podium (the Hub Circuit's in its paddock, the raceway's winners' stage) and eases in:
-- the top three stand on their steps in their cars' colours, you on yours, cheering; their names go
-- up on the plates over the steps; confetti goes off either side. A few seconds, or SKIP (or a tap
-- anywhere), then the result card. Drawn on this screen only: the plates and the raceway's own
-- drivers are put back after.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HC = require(Shared:WaitForChild("HubCircuit")) :: any
local R = require(Shared:WaitForChild("Raceway")) :: any
local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any

local Podium = {}

Podium.SHOW_FOR = 4.5 -- seconds before the result card comes on its own
Podium.SKIP_W = 150 -- the SKIP button (px at the HUD's scale)
Podium.SKIP_H = 48
Podium.SKIP_TEXT = 22
Podium.BOTTOM = 28 -- the SKIP button's gap to the bottom of the screen
local KINDS = { "cheer", "fist", "wave" } -- 1st, 2nd, 3rd

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Where each place stands on a track's podium (feet, facing the audience), the plates' folder,
-- and the camera's start and end (from, at).
export type Stage = { spots: { CFrame }, plates: Instance?, from0: Vector3, from1: Vector3, at: Vector3, sides: { Vector3 }, own: { CFrame }? }
function Podium.stageOf(trackId: string): Stage
	if trackId == "raceway" then
		local P = R.PLACE
		local place = CFrame.new(P.x, P.y, P.z) * CFrame.Angles(0, P.yaw, 0)
		local q = R.PODIUM
		local cf = place * CFrame.lookAt(Vector3.new(q.x, R.TOP, q.z), Vector3.new(q.x + 1, R.TOP, q.z))
		-- (client/Raceway's steps: 2, 1, 3 at x -14, 0, 14, tops 1.5 + 8, 12, 5; its own drivers
		-- stand 2.5 to the left of each step's middle, where these go while they're hidden.)
		local steps = { [1] = { 0, 12 }, [2] = { -14, 8 }, [3] = { 14, 5 } }
		local spots = {}
		for i = 1, 3 do
			local s = steps[i]
			spots[i] = cf * CFrame.new(s[1] - 2.5, 1.5 + s[2], 1)
		end
		local plates: Instance? = nil
		for _, c in workspace:GetChildren() do
			local r = if c.Name == "Raceway" then c else c:FindFirstChild("Raceway")
			if r and r:FindFirstChild("Podium1") then
				plates = r
				break
			end
		end
		return {
			spots = spots,
			plates = plates,
			own = spots,
			from0 = (cf * CFrame.new(0, 24, -58)).Position,
			from1 = (cf * CFrame.new(0, 22, -44)).Position,
			at = (cf * CFrame.new(0, 13, 0)).Position,
			sides = { (cf * CFrame.new(-34, 2, -2)).Position, (cf * CFrame.new(34, 2, -2)).Position },
		}
	end
	local Pd = HC.PODIUM
	local TOP = HC.TOP
	local face = Vector3.new(0, 0, -1) -- the Hub Circuit's podium faces -z
	local steps = { [1] = { 0, 12 }, [2] = { -14, 8 }, [3] = { 14, 5 } }
	local spots = {}
	for i = 1, 3 do
		local s = steps[i]
		local at = Vector3.new(Pd.x + s[1], TOP + 1 + s[2], Pd.z)
		spots[i] = CFrame.lookAt(at, at + face)
	end
	return {
		spots = spots,
		plates = workspace:FindFirstChild("HubCircuit", true),
		from0 = Vector3.new(Pd.x, TOP + 12, Pd.z - 52),
		from1 = Vector3.new(Pd.x, TOP + 13, Pd.z - 40),
		at = Vector3.new(Pd.x, TOP + 13, Pd.z),
		sides = { Vector3.new(Pd.x - 34, TOP + 2, Pd.z - 2), Vector3.new(Pd.x + 34, TOP + 2, Pd.z - 2) },
	}
end

-- (The confetti comes from just out of the camera's frame either side and flies in.)
-- Shows the podium: trackId, the race's places in order ({ name, color = "#hex", me }), my car's
-- colour, the screen to put SKIP on (ctx.gui), then onDone. Returns a function that ends it at
-- once (and calls onDone).
function Podium.show(trackId: string, places: { any }, mine: Color3, gui: Instance?, onDone: () -> ()): () -> ()
	local Raceway = require(script.Parent:WaitForChild("Raceway")) :: any
	local folk = Raceway.folk
	local phone = Detail.phone() or Detail.low()
	local rng = Random.new(os.time())
	local stage = Podium.stageOf(trackId)
	local folder = Instance.new("Folder")
	folder.Name = "PodiumMoment"
	folder.Parent = workspace
	local player = Players.LocalPlayer
	local okn, shown = pcall(function()
		return player.DisplayName
	end)
	local myName = if okn and type(shown) == "string" and shown ~= "" then shown else if player then player.Name else "You"

	-- ── The raceway's own drivers step down while this runs (client/Raceway draws three on the
	-- steps, where these stand): whatever of its drawing stands in those spots is hidden on this
	-- screen, looked for again a moment later (its people come in a few at a time), put back after.
	local hidden: { BasePart } = {}
	local function hideOwn()
		local own = stage.own
		if not own then
			return
		end
		local drawn: Instance? = nil
		for _, c in workspace:GetChildren() do
			if c.Name == "Raceway" and c:IsA("Folder") and not c:FindFirstChild("Gantry") then
				drawn = c
			end
		end
		if not drawn then
			return
		end
		for _, p in drawn:GetDescendants() do
			if p:IsA("BasePart") and not p:GetAttribute("PodiumHid") then
				for _, cf in own do
					local o = cf:PointToObjectSpace(p.CFrame.Position)
					if math.abs(o.X) < 1.8 and o.Y > 0.2 and o.Y < 6.5 and math.abs(o.Z) < 1.5 then
						p.LocalTransparencyModifier = 1
						p:SetAttribute("PodiumHid", true)
						table.insert(hidden, p)
						break
					end
				end
			end
		end
	end
	hideOwn()
	for _, at in { 0.8, 2 } do
		task.delay(at, function()
			if folder.Parent then
				hideOwn()
			end
		end)
	end

	-- ── The top three on their steps ──
	local saved: { { l: TextLabel, text: string } } = {}
	for i = 1, math.min(3, #places) do
		local row = places[i]
		local okc, col = pcall(Color3.fromHex, tostring(row.color or ""))
		local shirt = if row.me then mine elseif okc then col else Color3.fromHex("#9e9e9e")
		local cf = stage.spots[i]
		local p = folk.personOf(rng, cf, shirt)
		p.cap = if row.me then Color3.new(1, 1, 1) else nil
		local m = Instance.new("Model")
		m.Name = "Person"
		folk.build(m, { { p = p, kind = KINDS[i], dressed = true } })
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		m.Parent = folder
		-- Their name on the plate over the step.
		local plate = stage.plates and stage.plates:FindFirstChild(`Podium{i}`, true)
		local g = plate and plate:FindFirstChildOfClass("SurfaceGui")
		local l = g and g:FindFirstChild("Name")
		if l and l:IsA("TextLabel") then
			table.insert(saved, { l = l, text = l.Text })
			l.Text = if row.me then myName else tostring(row.name)
		end
	end

	-- ── Confetti either side of the stage ──
	local count = if phone then 40 else 90
	for k, at in stage.sides do
		local aim = ((stage.at - at) * Vector3.new(1, 0, 1)).Unit + Vector3.new(0, 1.4, 0)
		local cf = CFrame.lookAt(at, at + aim)
		-- (An unseen emitter: on a wide phone screen a cannon would show at the frame's edge.)
		local barrel = part(folder, Vector3.new(1, 1, 1), cf, Color3.new(1, 1, 1))
		barrel.Transparency = 1
		local mouth = Instance.new("Attachment")
		mouth.CFrame = CFrame.new(0, 0, -1.6)
		mouth.Parent = barrel
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#ffd23f")),
			ColorSequenceKeypoint.new(0.35, Color3.fromHex("#ff5252")),
			ColorSequenceKeypoint.new(0.7, Color3.fromHex("#40c4ff")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#fff3c4")),
		})
		e.Size = NumberSequence.new(0.45)
		e.Lifetime = NumberRange.new(3, 3.8)
		e.Speed = NumberRange.new(22, 30)
		e.SpreadAngle = Vector2.new(25, 25)
		e.Acceleration = Vector3.new(0, -9, 0)
		e.Drag = 1.3
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-260, 260)
		e.EmissionDirection = Enum.NormalId.Front
		e.Parent = mouth
		task.delay(0.35 + k * 0.25, function()
			if folder.Parent then
				pcall(function()
					e:Emit(count)
				end)
			end
		end)
	end

	-- ── The camera: cut to the stage, ease in ──
	local cam = workspace.CurrentCamera
	local oldType = cam.CameraType
	local oldSubject = cam.CameraSubject
	local oldFov = cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 55
	cam.CFrame = CFrame.lookAt(stage.from0, stage.at)
	local t0 = os.clock()

	-- ── SKIP, bottom middle; a tap anywhere does the same ──
	local layer: TextButton? = nil
	local finished = false
	local conn: RBXScriptConnection? = nil
	local function finish()
		if finished then
			return
		end
		finished = true
		if conn then
			conn:Disconnect()
		end
		if layer then
			layer:Destroy()
		end
		for _, s in saved do
			if s.l.Parent then
				s.l.Text = s.text
			end
		end
		for _, p in hidden do
			if p.Parent then
				p.LocalTransparencyModifier = 0
				p:SetAttribute("PodiumHid", nil)
			end
		end
		cam.CameraType = oldType
		cam.CameraSubject = oldSubject
		cam.FieldOfView = oldFov
		folder:Destroy()
		onDone()
	end
	if gui then
		local o = Ui.new("TextButton", {
			Name = "PodiumSkip",
			Text = "",
			AutoButtonColor = false,
			ZIndex = 40,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Parent = gui,
		})
		o.Selectable = false
		o:SetAttribute("NoMotion", true)
		o.Activated:Connect(finish)
		layer = o
		Ui.buy({
			Name = "Skip",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -Podium.BOTTOM),
			Size = UDim2.fromOffset(Podium.SKIP_W, Podium.SKIP_H),
			ZIndex = 41,
			Parent = o,
		}, "SKIP", "green", finish, Podium.SKIP_TEXT)
	end
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local k = math.clamp(t / Podium.SHOW_FOR, 0, 1)
		local e = 1 - (1 - k) ^ 3
		cam.CFrame = CFrame.lookAt(stage.from0:Lerp(stage.from1, e), stage.at)
		if t >= Podium.SHOW_FOR then
			finish()
		end
	end)
	return finish
end

return Podium
