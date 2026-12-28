--!strict
-- The Sunrise Run on this player's screen (shared/MotorRing has the sun and the road; server/MotorNight
-- counts the checkpoints): the real Masquerade, once round the Ring Gallery and out of the front doors
-- while the sun comes in at the windows. A second in it and the car's stone, back at the last checkpoint.
-- client/MotorNight begins, steps and clears it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local M = require(Shared:WaitForChild("MotorMuseum")) :: any
local Pieces = require(Shared:WaitForChild("MotorNightKit")) :: any
local Ring = require(Shared:WaitForChild("MotorRing")) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local MotorKit = require(script.Parent.MotorKit) :: any
local RaceLock = require(script.Parent.RaceLock) :: any
local SandKit = require(script.Parent.SandKit) :: any

local Sunrise = {}

local player = Players.LocalPlayer
local api: any = nil
local set: any = nil
local marks: { any } = {}
local check = 1
local sun = 0
local started = 0
local moving = false

function Sunrise.on(): boolean
	return set ~= nil
end
function Sunrise.begin(given: any)
	Sunrise.clear()
	api = given
	set = MotorKit.build("SunriseRun", Pieces.suns())
	check, sun, moving, started = 1, 0, false, os.clock()
	-- (The tubs inside the front doors out of the way of the turn out, and of the camera behind it.)
	MotorKit.hide("inside/doortub", true)
	-- The checkpoints, each a green ring to drive over.
	for i = 2, #Ring.CHECKS do
		local out = {}
		local a, l = Ring.at(Ring.CHECKS[i])
		Pieces.ring(out, a, M.P + 0.06, l, 8, Pieces.GREEN, "check")
		marks[i] = MotorKit.build(`Checkpoint{i}`, out)
		marks[i].model.Parent = set.model
	end
	RaceLock.set("motorsunrise", function()
		api.ask("quit")
	end, true, "LEAVE")
	SandKit.play("prison-start", 1.05, 0.4)
end
function Sunrise.clear()
	if set then
		set.model:Destroy()
		MotorKit.hide("inside/doortub", false)
	end
	set, marks = nil, {}
	RaceLock.set("motorsunrise", nil)
end

function Sunrise.answer(result: string)
	if result == "check" then
		check = math.min(check + 1, #Ring.CHECKS)
		SandKit.play("bell", 0.9 + check * 0.08, 0.22)
	end
end

-- Stone: a grey flash, and back in the shade.
local function stone()
	if moving then
		return
	end
	moving = true
	SandKit.sfx("error")
	local f = SandKit.flash("#c9c4ba", 0.2)
	task.delay(0.32, function()
		local _, root, humanoid = SandKit.body()
		if root and humanoid and set then
			local a, l, da, dl = Ring.at(Ring.CHECKS[check])
			local x, z = M.toWorld(a, l)
			local fx, fz = M.toWorld(a + da, l + dl)
			local at = Vector3.new(x, M.worldY(M.P) + 0.4 + humanoid.HipHeight + root.Size.Y / 2, z)
			CarDrive.place(CFrame.lookAt(at, at + Vector3.new(fx - x, 0, fz - z)))
		end
		task.wait(0.25)
		SandKit.unflash(f)
		SandKit.toast("Turned to stone! Stay in the shade ☀️")
		sun, moving = 0, false
	end)
end

function Sunrise.step(dt: number, p: Vector3)
	if not set then
		return
	end
	local t = os.clock() - started
	for i in Ring.SUNS do
		MotorKit.paint(set.tags[`sun{i}`], nil, 1 - 0.7 * Ring.sunAt(i, t))
	end
	for i = 2, #Ring.CHECKS do
		if marks[i] then
			MotorKit.paint(marks[i].tags.check, nil, if i == check + 1 then 0.1 elseif i <= check then 1 else 0.7)
		end
	end
	if player:GetAttribute("Driving") ~= true or moving or t < 1.5 then
		return
	end
	local s, off = Ring.near(p.X, p.Z)
	-- (Out on the carpet, past the doors, there's no more to fear.)
	if p.Z < M.L1 - 2 and Ring.sunny(s, off, t) then
		sun += dt
		MotorKit.word("In the sun!", "#ff9a3d")
		if sun > Ring.STONE then
			stone()
		end
	else
		sun = 0
		MotorKit.word(if check == #Ring.CHECKS then "Out of the front doors!" elseif t < 6 then "One lap, out of the sun" else `Checkpoint {check - 1} of {#Ring.CHECKS - 1}`, "#ffe2a8")
	end
end

return Sunrise
