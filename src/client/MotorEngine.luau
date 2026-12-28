--!strict
-- The Engine Hall by night on this player's screen (shared/MotorNight has the pistons and the valves):
-- Big Six is running. Up the yellow ladder, over his six pistons (green is safe, orange about to fire),
-- a rest on the ledge at the far end, back along his valves and up to the spark on his head.
-- client/MotorNight builds, steps and clears it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local M = require(Shared:WaitForChild("MotorMuseum")) :: any
local Halls = require(Shared:WaitForChild("MotorHalls")) :: any
local Night = require(Shared:WaitForChild("MotorNight")) :: any
local Pieces = require(Shared:WaitForChild("MotorNightKit")) :: any
local MotorKit = require(script.Parent.MotorKit) :: any
local MotorMuseum = require(script.Parent.MotorMuseum) :: any
local SandKit = require(script.Parent.SandKit) :: any

local Engine = {}

local GREEN, ORANGE, RED = Color3.fromHex(Pieces.GREEN), Color3.fromHex(Pieces.ORANGE), Color3.fromHex("#ff5a4a")
local B = Halls.BIG_SIX
local REST = 0.55 -- how far round his crank is by day (shared/MotorHalls)
local LOW = 8 -- under this they've fallen

local api: any = nil
local set: any = nil
local spark: ProximityPrompt? = nil
local going = false
local check = false -- they've reached the ledge
local high = false -- they've been up there since they last fell
local thrown = 0
local asked = 0
local fired: { boolean } = {}

function Engine.build(given: any)
	api = given
	set = MotorKit.build("EngineHallNight", Pieces.engine())
	local L = Pieces.LADDER
	local truss = Instance.new("TrussPart")
	truss.Name = "EngineLadder"
	truss.Anchored = true
	truss.CastShadow = false
	truss.Color = Color3.fromHex("#f2c230")
	truss.Size = Vector3.new(2, math.floor(L.h / 2) * 2, 2)
	truss.CFrame = MotorKit.frame() * CFrame.new(L.a, L.y + truss.Size.Y / 2, L.l)
	truss.Parent = set.model
	local S = Night.SPARK
	local p = MotorKit.prompt(set, "SparkSpot", S.a, S.y + 2, S.l, "Light", "The spark", 11)
	p.Enabled = false
	p.Triggered:Connect(function()
		if going and os.clock() - asked > 1 then
			asked = os.clock()
			api.ask("engine")
		end
	end)
	spark = p
end
function Engine.clear()
	if set then
		set.model:Destroy()
	end
	set, spark, going = nil, nil, false
end
function Engine.begin()
	going, check, high = true, false, false
	if spark then
		spark.Enabled = true
	end
end
function Engine.busy(): boolean
	return going
end
function Engine.stop()
	going = false
	if spark then
		spark.Enabled = false
	end
end
function Engine.answer(_result: string)
	Engine.stop()
	SandKit.play("rescue-rumble", 1.3, 0.25)
end

-- Back up to where they'd got to.
local function back(words: string)
	high = false
	local D = if check then Night.LEDGE else Night.LANDING
	SandKit.move(MotorKit.spot(D.a, D.y, D.l, if check then -1 else 1, 0), { colour = "#2a1016", fade = 0.2, words = words })
end

-- The pistons, rods and crank, where they are at t.
local function turn(t: number)
	local turned = Night.crank(t)
	for i = 1, 6 do
		local a = B.a + B.first + (i - 1) * B.step
		local _, z0, top0 = Halls.stroke(i, REST)
		local _, z, top = Halls.stroke(i, turned)
		MotorKit.put(MotorMuseum.tagged[`inside/piston{i}`], CFrame.new(0, top - top0, 0))
		local axle = CFrame.new(a, M.F + B.crank, B.l)
		MotorKit.put(MotorMuseum.tagged[`inside/crank{i}`], axle * CFrame.Angles(B.phase[i] + turned, 0, 0) * axle:Inverse())
		local lean0, lean = math.asin(math.clamp(z0 / B.rod, -1, 1)), math.asin(math.clamp(z / B.rod, -1, 1))
		MotorKit.put(MotorMuseum.tagged[`inside/rod{i}`], CFrame.new(a, M.F + top, B.l) * CFrame.Angles(lean0 - lean, 0, 0) * CFrame.new(-a, -(M.F + top0), -B.l))
	end
end

function Engine.step(_dt: number, p: Vector3)
	if not set then
		return
	end
	local here = M.hallAt(p.X, p.Z) == "engine"
	if not here then
		if going then
			-- (Walked out: to be begun again.)
			Engine.stop()
			MotorKit.word(nil)
		end
		if p.Z > -30 then
			return
		end
	end
	local t = workspace:GetServerTimeNow() % 3600
	turn(t)
	local _, root, humanoid = SandKit.body()
	local feet = if root and humanoid then p.Y - root.Size.Y / 2 - humanoid.HipHeight else p.Y - 3
	local free = root ~= nil and not SandKit.moving and os.clock() > thrown
	for i = 1, 6 do
		local a = B.a + B.first + (i - 1) * B.step
		local top = Night.pistonTop(i, t)
		local is = Night.piston(i, t)
		MotorKit.put(set.tags[`pad{i}`], CFrame.new(0, top, 0))
		MotorKit.put(set.tags[`ring{i}`], CFrame.new(0, top, 0))
		local blink = is == "warn" and math.sin(t * 16) > 0
		MotorKit.paint(set.tags[`ring{i}`], if is == "safe" then GREEN elseif is == "fire" then RED else ORANGE, if blink then 0.35 else 0)
		if is == "fire" and not fired[i] and here then
			SandKit.play("rescue-clunk", 0.6 + i * 0.03, math.clamp(0.4 - math.abs(p.X - a) / 160, 0.06, 0.4))
		end
		fired[i] = is == "fire"
		if is == "fire" and free and root and (p.X - a) ^ 2 + (p.Z - B.l) ^ 2 < (B.r + 0.4) ^ 2 and feet > top - 3 and feet < top + 3 then
			free = false
			thrown = os.clock() + 1.2
			root.AssemblyLinearVelocity = MotorKit.frame():VectorToWorldSpace(Vector3.new(0, 78, 20))
			SandKit.play("boost", 1.1, 0.25)
			api.fail()
			task.delay(0.55, back, "Whoosh! Hop off before the ring turns orange 🔥")
		end
	end
	for i in Night.VALVES do
		local down, soon = Night.valve(i, t)
		local at = CFrame.new(0, -down * Night.VALVE.drop, 0)
		MotorKit.put(set.tags[`valve{i}`], at)
		MotorKit.put(set.tags[`valvering{i}`], at)
		MotorKit.paint(set.tags[`valvering{i}`], if down > 0 then RED elseif soon then ORANGE else GREEN)
	end
	local lit = api.state().done[2]
	MotorKit.paint(set.tags.spark, Color3.fromHex(if lit then "#8fe8ff" else "#ffd97a"), if lit then 0 else 0.15 + 0.3 * (0.5 + 0.5 * math.sin(t * 5)))
	MotorKit.paint(set.tags.check, if check then GREEN else ORANGE)
	-- (Up the ladder without a word to Big Six: that's a go too.)
	local L, D = Night.LEDGE, Night.LANDING
	if not going and here and feet > D.y - 1 and feet < D.y + 4 and math.abs(p.X - D.a) < D.w / 2 and api.may("engine") and os.clock() - asked > 1.5 then
		asked = os.clock()
		api.ask("start", "engine")
	end
	if not going or not here then
		return
	end
	if feet > D.y - 2 then
		high = true
	end
	if not check and feet > L.y - 1 and feet < L.y + 5 and math.abs(p.X - L.a) < L.w / 2 and math.abs(p.Z - L.l) < L.d / 2 then
		check = true
		SandKit.play("bell", 1, 0.22)
		SandKit.toast("Safe here! Now hop along the valves to his head ⬆️")
	end
	if high and free and feet < LOW then
		api.fail()
		back(if check then "Back on the ledge. Wait for a green ring" else "Back up top. Wait for a green ring")
	end
	MotorKit.word(if feet < D.y - 2 then "Climb the yellow ladder" elseif check then "Hop the valves to the spark" else "Hop the pistons. Green is safe", "#ffd97a")
end

return Engine
