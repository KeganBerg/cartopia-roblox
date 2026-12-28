--!strict
-- The Crash Lab by night on this player's screen (shared/MotorNight has the Bumps' way of walking): three
-- fuses from the crate by the way in to the board on the far wall, one at a time. The Bumps only move
-- while they're off your screen (or the lights are); touched, that fuse goes back in its crate. Everybody
-- has Bumps of their own. client/MotorNight builds, steps and clears it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local M = require(Shared:WaitForChild("MotorMuseum")) :: any
local Halls = require(Shared:WaitForChild("MotorHalls")) :: any
local Night = require(Shared:WaitForChild("MotorNight")) :: any
local Pieces = require(Shared:WaitForChild("MotorNightKit")) :: any
local GetIn = require(script.Parent.GetIn) :: any
local MotorKit = require(script.Parent.MotorKit) :: any
local MotorMuseum = require(script.Parent.MotorMuseum) :: any
local SandKit = require(script.Parent.SandKit) :: any

local Crash = {}

local GREEN, DIM = Color3.fromHex(Pieces.GREEN), Color3.fromHex("#3d4652")
local BOARD = Halls.FUSE_BOARD

local api: any = nil
local set: any = nil
local take: ProximityPrompt? = nil
local put: ProximityPrompt? = nil
local going = false
local carrying = false
local wants = false -- a fuse asked for before the go had begun
local trip = 1 -- the fuse they're on
local bumps: { any } = {}
local sent = 0
local dark: Frame? = nil

local function stand()
	bumps = {}
	for i, b in Halls.BUMPS do
		bumps[i] = { a = b.a, l = b.l, face = math.atan2(b.da, b.dl), heard = 0 }
	end
end

local function hold(on: boolean)
	carrying = on
	GetIn.heavy = on
	GetIn.speedScale = if on then Night.BUMP.carry / 16 else 1
	if set then
		MotorKit.paint(set.tags.boardring, GREEN, if on then 0.1 else 1)
	end
	if put then
		put.Enabled = on
	end
end

local function shade(k: number)
	if k <= 0 and not dark then
		return
	end
	local f = dark
	if not f or not f.Parent then
		local hud = SandKit.hud()
		if not hud then
			return
		end
		f = Instance.new("Frame")
		f.Name = "LabDark"
		f.BackgroundColor3 = Color3.fromHex("#05070d")
		f.BorderSizePixel = 0
		f.Position, f.Size = UDim2.fromScale(-0.2, -0.2), UDim2.fromScale(1.4, 1.4)
		f.ZIndex = -5
		f.Active = false
		f.Parent = hud
		dark = f
	end
	(f :: Frame).BackgroundTransparency = 1 - k
end

function Crash.build(given: any)
	api = given
	set = MotorKit.build("CrashLabNight", Pieces.crash())
	stand()
	local b = Night.BOX
	local t = MotorKit.prompt(set, "FuseBox", b.a, 3.4, b.l, "Take", "Fuse", 9)
	t.Triggered:Connect(function()
		if carrying or SandKit.moving or not SandKit.afoot() then
			return
		elseif not going then
			if api.may("crash") then
				wants = true
				api.ask("start", "crash")
			end
			return
		end
		hold(true)
		SandKit.play("rescue-clunk", 1.5, 0.15)
	end)
	take = t
	local q = MotorKit.prompt(set, "FuseBoard", BOARD.a - 3, 5, BOARD.l, "Put in", "Fuse", 9)
	q.Triggered:Connect(function()
		if carrying and os.clock() - sent > 1 then
			sent = os.clock()
			api.ask("fuse")
		end
	end)
	put = q
	hold(false)
end
function Crash.clear()
	hold(false)
	if set then
		set.model:Destroy()
	end
	if dark then
		dark:Destroy()
	end
	set, take, put, going, dark = nil, nil, nil, false, nil
end
function Crash.begin()
	going, trip = true, 1
	stand()
	if wants then
		wants = false
		hold(true)
	end
end
function Crash.busy(): boolean
	return going
end
function Crash.stop()
	going = false
	hold(false)
	shade(0)
end
function Crash.answer(result: string)
	hold(false)
	SandKit.play("bell", 0.9 + trip * 0.1, 0.25)
	if result == "next" then
		trip += 1
		SandKit.toast(if trip == 3 then "Last fuse! The lights are flickering 💡" else "One lamp lit. Back for the next fuse")
	else
		Crash.stop()
	end
end

-- Whether they can see somebody standing at (a, l): any of it on their screen.
local function watched(cam: Camera, a: number, l: number): boolean
	local size = cam.ViewportSize
	for _, y in { 0.5, 3.4, 6 } do
		local at, front = cam:WorldToViewportPoint(MotorKit.frame() * Vector3.new(a, M.F + y, l))
		if front and at.X > -30 and at.X < size.X + 30 and at.Y > -30 and at.Y < size.Y + 30 then
			return true
		end
	end
	return false
end

function Crash.step(dt: number, p: Vector3)
	if not set then
		return
	end
	local here = M.hallAt(p.X, p.Z) == "crash"
	local done = api.state().done[3]
	local lamps = if going then trip - 1 elseif done then #Night.TRIPS else 0
	for i = 1, 3 do
		MotorKit.hide(`inside/fuse{i}`, i > lamps)
		MotorKit.paint(MotorMuseum.tagged[`inside/fuselamp{i}`], if i <= lamps then GREEN else DIM)
		MotorKit.paint(set.tags[`spare{i}`], nil, if i <= lamps or (carrying and i == lamps + 1) then 1 else 0)
	end
	if take then
		take.Enabled = not carrying and (going or api.may("crash"))
	end
	if not here then
		if going then
			Crash.stop()
			MotorKit.word(nil)
		end
		if p.X < 20 then
			return
		end
	end
	local clock = os.clock()
	local black, soon = false, false
	if going and here and carrying then
		black, soon = Night.dark(trip, clock)
	end
	shade(if black then 0.93 elseif soon and math.sin(clock * 30) > 0.2 then 0.35 else 0)
	local _, root = SandKit.body()
	local cam = workspace.CurrentCamera
	local out = if going then Night.TRIPS[trip] or 0 else #bumps
	local others = {}
	for i = 1, out do
		table.insert(others, bumps[i])
	end
	for i, b in bumps do
		local live = i <= out
		MotorKit.hide(`inside/bump{i}`, not live)
		if live and going and carrying and here and cam and root and not SandKit.moving then
			if black or not watched(cam, b.a, b.l) then
				local to = Night.bumpStep(b, others, p.X, p.Z, Night.BUMP.speed[trip], math.min(dt, 0.1))
				b.heard += math.sqrt((to.a - b.a) ^ 2 + (to.l - b.l) ^ 2)
				b.a, b.l = to.a, to.l
				b.face = math.atan2(p.X - b.a, p.Z - b.l)
				-- (Rubber feet on concrete: the only warning there is.)
				if b.heard > 5 then
					b.heard = 0
					local near = 1 - math.sqrt((p.X - b.a) ^ 2 + (p.Z - b.l) ^ 2) / 60
					if near > 0 then
						SandKit.play("arcade-bump", 0.55 + i * 0.03, 0.05 + near * 0.1)
					end
				end
			end
			if Night.bumpTouch(b, p.X, p.Z) then
				hold(false)
				stand()
				SandKit.sfx("error")
				api.fail()
				SandKit.move(MotorKit.spot(Night.BOX.a - 1, 0, Night.BOX.l - 6, 1, -0.6), { colour = "#0a0f18", fade = 0.2, words = "Gotcha! Keep the Bumps on your screen 👀" })
				break
			end
		end
		local home = Halls.BUMPS[i]
		local turn = b.face - math.atan2(home.da, home.dl)
		MotorKit.put(MotorMuseum.tagged[`inside/bump{i}`], CFrame.new(b.a, 0, b.l) * CFrame.Angles(0, turn, 0) * CFrame.new(-home.a, 0, -home.l))
	end
	if carrying and root then
		-- (In both hands, out in front.)
		MotorKit.put(set.tags.carried, MotorKit.frame():Inverse() * root.CFrame * CFrame.new(0, -0.2, -1.9) * CFrame.Angles(0, 0, math.rad(12)) * CFrame.new(0, 40, 0))
	else
		MotorKit.put(set.tags.carried, CFrame.identity)
	end
	if going and here then
		MotorKit.word(if carrying then `Fuse {trip} of {#Night.TRIPS}. Take it to the board` else `Fuse {trip} of {#Night.TRIPS}. Take it from the crate`, "#7fe0ff")
	end
end

return Crash
