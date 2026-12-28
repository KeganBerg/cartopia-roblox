--!strict
-- The Dark Drive on the player's screen (shared/PrisonRun has the way and the lights, server/Prison
-- counts the checkpoints): Vane's finished car with its lights off, seven searchlights swinging over the
-- yard, faint chalk arrows to follow, and Officer Hargreave at the gate, who lets you go with a salute.
-- Caught in a light, the car's back at the last checkpoint. client/Prison calls it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gull = require(Shared:WaitForChild("Blackgull")) :: any
local Run = require(Shared:WaitForChild("PrisonRun")) :: any
local Places = require(Shared:WaitForChild("PrisonPlaces")) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local Island = require(script.Parent.Blackgull) :: any
local PastWear = require(script.Parent.PastWear) :: any
local RaceLock = require(script.Parent.RaceLock) :: any
local SandKit = require(script.Parent.SandKit) :: any
local TownLife = require(script.Parent.TownLife) :: any
local Ui = require(script.Parent.Ui) :: any

local Drive = {}

local player = Players.LocalPlayer
local model: Model? = nil
local lamps: { { b: Part, pool: Part, pool2: Part } } = {}
local arrows: { { part: Part, s: number } } = {}
local officer: any = nil
local word: any = nil
local lit = 0
local check = 1
local over: number? = nil -- since they got through the gate
local started = 0
local moving = false

local LEG = TownLife.LEG :: number

local function world(u: number, y: number, v: number): Vector3
	local x, z = Gull.fromIsland(u, v)
	return Vector3.new(x, y, z)
end

function Drive.on(): boolean
	return model ~= nil and over == nil
end

function Drive.clear()
	if model then
		model:Destroy()
	end
	model, officer, over = nil, nil, nil
	lamps, arrows = {}, {}
	if word then
		word:Destroy()
		word = nil
	end
	Island.lampsOff, Island.driving = false, false
	RaceLock.set("blackgull", nil)
end

local function build()
	local m = Instance.new("Model")
	m.Name = "DarkDrive"
	m.Parent = workspace
	model = m
	Island.lampsOff, Island.driving = true, true
	for i, B in Run.BEAMS do
		local t = Places.TOWERS[B.tower]
		local _, b, _, p1, p2 = Island.lamp(m, world(t[1], Gull.TOP + 73, t[2]), B.r)
		lamps[i] = { b = b, pool = p1, pool2 = p2 }
	end
	-- (Chalk arrows Vane left along the way, that catch what light there is.)
	local s = 26
	while s < Run.LEN - 14 do
		local u, v, yaw = Run.at(s)
		local at = CFrame.new(world(u, Gull.TOP + 0.16, v)) * CFrame.Angles(0, yaw, 0)
		for _, k in { -1, 1 } do
			local p = Instance.new("Part")
			p.Name = "ChalkArrow"
			p.Anchored = true
			p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
			p.Size = Vector3.new(0.9, 0.12, 4)
			p.Color = Color3.fromHex("#9fe8ff")
			p.Material = Enum.Material.Neon
			p.Transparency = 0.25
			p.CFrame = at * CFrame.new(k * 1.25, 0, 0) * CFrame.Angles(0, k * 0.7, 0)
			p.Parent = m
			table.insert(arrows, { part = p, s = s })
		end
		s += 26
	end
	pcall(function()
		officer = PastWear.figure("hargreave", 4, m, 1.06, "torch")
	end)
end

local function banner(text: string, colour: string)
	if word then
		word.Text = text
		word.TextColor3 = Color3.fromHex(colour)
	end
end

-- Back at the last checkpoint, behind a pale fade.
local function caught()
	if moving then
		return
	end
	moving = true
	SandKit.sfx("error")
	local f = SandKit.flash("#fff1c8", 0.18)
	task.delay(0.3, function()
		local _, root, humanoid = SandKit.body()
		if root and humanoid and model then
			local u, v, yaw = Run.at(math.max(2, Run.CHECKS[check]))
			CarDrive.place(CFrame.new(world(u, Gull.TOP + 0.8 + humanoid.HipHeight + root.Size.Y / 2, v)) * CFrame.Angles(0, yaw, 0))
		end
		task.wait(0.25)
		SandKit.unflash(f)
		SandKit.toast("The light found you! Wait in the dark till it swings away 🔦")
		lit, moving = 0, false
	end)
end

function Drive.answer(result: string, ask: (string, string?) -> ())
	if result == "go" then
		Drive.clear()
		check, lit, moving, started = 1, 0, false, os.clock()
		build()
		local hud = SandKit.hud()
		if hud then
			word = Ui.text({ Name = "DarkDrive", Text = "", TextSize = 30, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromOffset(560, 40), Parent = hud })
		end
		banner("Follow the arrows. Keep out of the lights", "#ffffff")
		RaceLock.set("blackgull", function()
			ask("quit")
		end, true, "LEAVE")
		SandKit.play("prison-start", 1, 0.45)
	elseif result == "check" then
		check = math.min(check + 1, #Run.CHECKS)
		SandKit.play("bell", 0.9 + check * 0.04, 0.22)
	elseif result == "out" then
		over = os.clock()
		RaceLock.set("blackgull", nil)
		banner("", "#ffffff")
		SandKit.sfx("win")
		Island.dawn()
		SandKit.toast("Officer Hargreave salutes. \"Drive safe, whoever you are.\" 🫡")
	elseif result == "left" then
		local was = model ~= nil
		Drive.clear()
		if was then
			SandKit.toast("The car's back in Vane's garage. Climb down at the coal store")
		end
	elseif result == "car" then
		SandKit.toast("The car isn't ready yet. Try again in a moment")
	end
end

local function stepOfficer(p: Vector3)
	local f, cam = officer, workspace.CurrentCamera
	if not f or not cam then
		return
	end
	-- (By the gatehouse, on the driver's side, saluting as the car comes by.)
	local at = world(17, Gull.TOP, 236)
	local d = p - at
	local near = d.Magnitude < 90
	local yaw = if near then math.atan2(d.X, d.Z) else math.pi
	local list: { BasePart }, cfs: { CFrame } = {}, {}
	TownLife.pose(f, CFrame.new(at) * CFrame.Angles(0, yaw, 0), {
		hip = LEG,
		lean = 0,
		twist = 0,
		nod = 0,
		look = 0,
		legs = { { 0, 0 }, { 0, 0 } },
		arms = { CFrame.Angles(0, 0, -0.08), if near then CFrame.Angles(-2.5, 0, 0) * CFrame.Angles(0, 0, -0.35) else CFrame.Angles(-1.2, 0, 0) },
	}, cam.CFrame.Position, list, cfs)
	if #list > 0 then
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Drive.step(dt: number, now: number, p: Vector3, u: number, v: number)
	if not model then
		return
	end
	local parts, cfs = {}, {}
	for i, l in lamps do
		local a, b = Run.beamAt(i, now)
		local at = world(a, Gull.TOP + 0.34, b)
		local flat = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
		table.insert(parts, l.b)
		table.insert(cfs, CFrame.new(at + Vector3.new(0, 1.4, 0)))
		table.insert(parts, l.pool)
		table.insert(cfs, flat)
		table.insert(parts, l.pool2)
		table.insert(cfs, flat + Vector3.new(0, 0.05, 0))
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	stepOfficer(p)
	local since = over
	if since then
		if os.clock() - since > 25 then
			Drive.clear()
		end
		return
	end
	local _, s = Run.near(u, v)
	-- (A ripple runs along the arrows ahead.)
	for _, a in arrows do
		local d = a.s - s
		a.part.Transparency = if d < -4 or d > 170 then 1 else 0.2 + 0.5 * (0.5 + 0.5 * math.sin(a.s * 0.12 - now * 5))
	end
	if player:GetAttribute("Driving") ~= true or moving or os.clock() - started < 1.5 then
		return
	end
	if Run.lit(u, v, now) then
		lit += dt
		banner("In the light!", "#ff8a6a")
		if lit > Run.LIT then
			caught()
		end
	else
		lit = 0
		if os.clock() - started > 7 then
			banner(`{check} of {#Run.CHECKS - 1}`, "#ffe2a8")
		end
	end
end

return Drive
