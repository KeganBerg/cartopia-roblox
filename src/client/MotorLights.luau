--!strict
-- The Hall of Lights by night on this player's screen (shared/MotorNight has the rounds): the Duchess's
-- lamps throw the three sculptures' shadows on the screen, and each press turns one an eighth of the way
-- round until nose, cabin and tail make a car. client/MotorNight builds, steps and clears it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local M = require(Shared:WaitForChild("MotorMuseum")) :: any
local Halls = require(Shared:WaitForChild("MotorHalls")) :: any
local Night = require(Shared:WaitForChild("MotorNight")) :: any
local Pieces = require(Shared:WaitForChild("MotorNightKit")) :: any
local MotorKit = require(script.Parent.MotorKit) :: any
local MotorMuseum = require(script.Parent.MotorMuseum) :: any
local SandKit = require(script.Parent.SandKit) :: any

local Lights = {}

local GOLD, GREEN = Color3.fromHex("#ffd97a"), Color3.fromHex("#5ce39a")
local EIGHTH = math.pi * 2 / Night.TURNS

local api: any = nil
local set: any = nil
local shadows: any = nil
local prompts: { ProximityPrompt } = {}
local beams: { { from: Part, to: Part } } = {}
local round = 0 -- 0: not begun
local from = 0 -- when this round began
local moved = 0 -- how many times its light has
local turns = { 0, 0, 0 }
local shown = { 0, 0, 0 } -- how far round each is drawn, in eighths, easing to where it is
local slide = 0
local sent = 0
local pressed = 0
local won = false -- the last round's done: nothing more to say

local function where(): { number }
	return Night.shadowAt(api.user, math.max(round, 1), turns, if round == 3 then moved else 0)
end
local function open(k: number)
	round, from, moved, sent, won = k, os.clock(), 0, 0, false
	turns = { 0, 0, 0 }
	if set then
		MotorKit.paint(set.tags.chain, nil, if k == 2 then 0 else 1)
	end
	for i, p in prompts do
		p.Enabled = true
	end
end

local function turn(i: number)
	if round == 0 or sent > 0 or os.clock() - pressed < 0.12 then
		return
	end
	pressed = os.clock()
	turns[i] += 1
	SandKit.play("rescue-clunk", 1.2 + i * 0.1, 0.18)
end

function Lights.build(given: any)
	api = given
	set = MotorKit.build("HallOfLightsNight", Pieces.lights())
	shadows = MotorKit.build("CarShadow", Pieces.shadows())
	MotorKit.paint(set.tags.chain, nil, 1)
	for i, s in Halls.SCULPTURES do
		local p = MotorKit.prompt(set, `Turn{i}`, s.a + 4, 3.4, s.l, "Turn", "Shadow piece", 9.5)
		p.UIOffset = Vector2.new(0, 90) -- (over their head, not on them: it counts upward)
		p.Enabled = false
		p.Triggered:Connect(function()
			turn(i)
		end)
		prompts[i] = p
	end
	local D = Halls.DUCHESS
	for i, q in { -2.6, 2.6 } do
		local function part(at: Vector3): Part
			local e = Instance.new("Part")
			e.Name = "LampRay"
			e.Anchored, e.Transparency = true, 1
			e.CanCollide, e.CanTouch, e.CanQuery = false, false, false
			e.Size = Vector3.new(0.4, 0.4, 0.4)
			e.CFrame = MotorKit.frame() * CFrame.new(at)
			e.Parent = set.model
			return e
		end
		local a, b = part(Vector3.new(D.a - 8.2, M.F + 5.5, D.l + q)), part(Vector3.new(Halls.SCREEN.a + 1, M.F + Pieces.SHADOW.y - 3, D.l + q * 4))
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = a, b
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Width0, beam.Width1 = 1.8, 26
		beam.FaceCamera = true
		beam.LightEmission, beam.LightInfluence = 0.5, 0
		beam.Color = ColorSequence.new(Color3.fromHex("#ffe3a6"))
		beam.Transparency = NumberSequence.new(0.7, 0.95)
		beam.Parent = a
		beams[i] = { from = a, to = b }
	end
	round = 0
	-- (Done already: the shadow stands there whole.)
	turns = { 0, 0, 0 }
end
function Lights.clear()
	if set then
		set.model:Destroy()
		shadows.model:Destroy()
	end
	set, shadows, prompts, beams, round = nil, nil, {}, {}, 0
	MotorMuseum.held = false
end
-- The view turned level to the screen, from behind them, for them to move as they like from there.
local function face()
	local cam = workspace.CurrentCamera
	local _, root = SandKit.body()
	if cam and root and cam.CameraType == Enum.CameraType.Custom then
		local to = MotorKit.frame():VectorToWorldSpace(Vector3.new(-1, 0, 0))
		local at = root.Position + Vector3.new(0, 2.5, 0)
		cam.CFrame = CFrame.lookAt(at - to * 14, at)
	end
end
function Lights.begin()
	open(1)
	face()
	SandKit.toast("Round 1 of 3. Make one car out of the three shadows")
end
function Lights.busy(): boolean
	return round > 0
end
function Lights.stop()
	round = 0
	for _, p in prompts do
		p.Enabled = false
	end
end

function Lights.answer(result: string)
	if result == "next" then
		SandKit.sfx("sparkle")
		task.delay(1.4, function()
			if set and round > 0 and round < Night.ROUNDS then
				open(round + 1)
				SandKit.toast(if round == 2 then "Round 2. Now they're chained: turning one turns the next 🔗" else "Round 3. The light moves. Turn them back into place each time 💡")
			end
		end)
	elseif result == "wrong" then
		sent = 0
	else
		won = true
		task.delay(1.4, Lights.stop)
	end
end

function Lights.step(dt: number, p: Vector3)
	if not set or not api then
		return
	end
	local clock = os.clock()
	local done = api.state().done[1]
	local here = M.hallAt(p.X, p.Z) == "lights"
	MotorMuseum.held = true
	if round == 3 and sent == 0 then
		local n = math.floor((clock - from) / Night.LIGHT_EVERY)
		if n > moved then
			moved = n
			SandKit.play("boost", 0.6, 0.1)
		end
	end
	if round > 0 and not here then
		-- (Walked off: the go's over, to be begun again.)
		Lights.stop()
		MotorKit.word(nil)
	end
	local at = if round > 0 then where() elseif done then { 0, 0, 0 } else { 3, 5, 2 }
	for i = 1, 3 do
		-- (The way it turned: on round, never back past where it was.)
		local gap = (at[i] - shown[i] + Night.TURNS / 2) % Night.TURNS - Night.TURNS / 2
		shown[i] += gap * (1 - math.exp(-11 * dt))
		shown[i] %= Night.TURNS
	end
	slide = MotorKit.ease(slide, if round == 3 then (if moved % 2 == 0 then -4.5 else 4.5) else 0, 3, dt)
	if here or p.X < 0 then
		local S = Pieces.SHADOW
		for i = 1, 3 do
			MotorKit.put(shadows.tags[`shadow{i}`], CFrame.new(S.a, S.y, S.l + slide + Pieces.SHADOW_AT[i]) * CFrame.Angles(shown[i] * EIGHTH, 0, 0))
			local s = Halls.SCULPTURES[i]
			MotorKit.put(MotorMuseum.tagged[`inside/sculpture{i}`], CFrame.new(s.a, 0, s.l) * CFrame.Angles(0, shown[i] * EIGHTH, 0) * CFrame.new(-s.a, 0, -s.l))
			MotorKit.paint(set.tags[`turn{i}`], if at[i] == 0 and (round > 0 or done) then GREEN else GOLD, if round > 0 or done then 0.15 else 0.7)
		end
		for i, b in beams do
			local q = if i == 1 then -2.6 else 2.6
			MotorKit.putPart(b.to, MotorKit.frame() * CFrame.new(Halls.SCREEN.a + 1, M.F + Pieces.SHADOW.y - 3, Pieces.SHADOW.l + q * 4 + slide * 1.6))
		end
	end
	if round == 0 or won then
		return
	end
	if round == 3 then
		local left = math.ceil(Night.LIGHT_EVERY - (clock - from) % Night.LIGHT_EVERY)
		MotorKit.word(`The light moves in {left}`, if left <= 3 then "#ff9a3d" else "#ffd97a")
	else
		MotorKit.word(`Round {round} of {Night.ROUNDS}`, "#ffd97a")
	end
	local right = Night.shadowRight(at)
	if right and sent == 0 and clock - pressed > 0.35 then
		sent = clock
		api.ask("lights", `{round}|{turns[1]},{turns[2]},{turns[3]}|{moved}`)
	elseif sent > 0 and clock - sent > 3 and not right then
		sent = 0
	end
end

return Lights
