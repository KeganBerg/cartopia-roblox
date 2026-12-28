--!strict
-- The Ring Gallery by night on this player's screen (shared/MotorRing has the road, the shutters and how
-- Pip drives): at the wheel of the museum's old fire engine, after Pip. A glowing plate drops its shutter;
-- box him in between two, three times. Everybody chases a Pip of their own. client/MotorNight builds,
-- steps and clears it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local M = require(Shared:WaitForChild("MotorMuseum")) :: any
local Halls = require(Shared:WaitForChild("MotorHalls")) :: any
local Pieces = require(Shared:WaitForChild("MotorNightKit")) :: any
local Ring = require(Shared:WaitForChild("MotorRing")) :: any
local MotorKit = require(script.Parent.MotorKit) :: any
local MotorMuseum = require(script.Parent.MotorMuseum) :: any
local RaceLock = require(script.Parent.RaceLock) :: any
local SandKit = require(script.Parent.SandKit) :: any

local Chase = {}

local GREEN, GOLD, RED = Color3.fromHex(Pieces.GREEN), Color3.fromHex(Pieces.GOLD), Color3.fromHex("#ff5a4a")
local SHUT_TOP = Pieces.SHUTTER.h

local player = Players.LocalPlayer
local api: any = nil
local model: Model? = nil
local shutters: { { leaf: any, housing: any, at: CFrame, down: number } } = {}
local plates: { any } = {}
local going = false
local round = 1
local shut: any = {}
local pip: any = nil
local face = 0 -- the way he's turned, easing round
local sent = 0
local since = 0
local held = 0 -- until when he's sat there caught

function Chase.build(given: any)
	api = given
	local m = Instance.new("Model")
	m.Name = "RingGalleryNight"
	m.Parent = MotorMuseum.root or workspace
	model = m
	for k, s in Ring.SHUTTERS do
		local a, l, da, dl = Ring.at(s)
		local at = CFrame.new(a, M.P, l) * CFrame.Angles(0, Halls.facing(da, dl), 0)
		local leaf, housing = MotorKit.build(`Shutter{k}`, Pieces.shutter(k), at), MotorKit.build(`ShutterBox{k}`, Pieces.housing(), at)
		leaf.model.Parent, housing.model.Parent = m, m
		shutters[k] = { leaf = leaf, housing = housing, at = at, down = -1 }
	end
	for n, q in Ring.PLATES do
		local a, l, da, dl = Ring.at(q.s, q.off)
		plates[n] = MotorKit.build(`Plate{n}`, Pieces.plate(n), CFrame.new(a, M.P, l) * CFrame.Angles(0, Halls.heading(da, dl), 0))
		plates[n].model.Parent = m
	end
	shut = {}
	Chase.step(0, Vector3.zero)
end
function Chase.clear()
	Chase.stop()
	if model then
		model:Destroy()
	end
	model, shutters, plates = nil, {}, {}
end
function Chase.busy(): boolean
	return going
end
function Chase.begin()
	going, round, shut = true, 1, {}
	since, sent, held = os.clock(), 0, 0
	local s = Ring.near(Halls.PIP.a, Halls.PIP.l + 40)
	pip = Ring.pip((s + 75) % Ring.LEN)
	local _, _, da, dl = Ring.at(pip.s)
	face = Halls.heading(da, dl)
	RaceLock.set("motorchase", function()
		api.ask("quit")
	end, true, "LEAVE")
end
function Chase.stop()
	going, pip, shut = false, nil, {}
	RaceLock.set("motorchase", nil)
end
function Chase.answer(result: string)
	if result == "next" then
		round += 1
		held = os.clock() + 1.6
		SandKit.sfx("sparkle")
		SandKit.toast(if round == 2 then "Got him! Pip's quicker now. Two more" else "Got him again! Once more 🚒")
	elseif result ~= "left" then
		Chase.stop()
	end
end

-- Pip and his eyes, as if he stood at (a, l), turned to `heading`.
local function place(a: number, l: number, heading: number, hop: number)
	local q = Halls.PIP
	local at = CFrame.new(a, M.P + hop, l) * CFrame.Angles(0, heading, 0) * CFrame.new(-q.a, -(M.P + 0.8), -q.l)
	MotorKit.put(MotorMuseum.tagged["inside/pip"], at)
	MotorKit.put(api.eyes("eyespip"), at)
end

function Chase.step(dt: number, p: Vector3)
	if not model then
		return
	end
	local t = os.clock()
	-- Out of the engine (they hopped out, or it was taken back): over.
	if going and t - since > 4 and player:GetAttribute("Driving") ~= true then
		api.ask("quit")
		Chase.stop()
		MotorKit.word(nil)
	end
	local C = Ring.CATCHES[math.min(round, #Ring.CATCHES)]
	if going then
		Ring.tire(shut, C.hold, t)
		local s, off = Ring.near(p.X, p.Z)
		local plate = Ring.plateAt(s, off)
		if plate and held < t and Ring.press(shut, plate.shutter, t) then
			SandKit.play("rescue-clunk", 0.8, 0.35)
		end
		if held > t then
			-- (Caught: he bounces on his springs.)
			local a, l = Ring.at(pip.s, pip.off)
			place(a, l, face, math.abs(math.sin(t * 9)) * 0.7)
			if held - t < 0.3 then
				shut = {}
			end
		else
			local said = Ring.step(pip, shut, s, off, C.speed, t, math.min(dt, 0.1))
			if said then
				SandKit.play("boost", if said == "slip" then 1.5 else 1.3, 0.12)
			end
			local a, l, da, dl = Ring.at(pip.s, pip.off)
			local want = Halls.heading(da * pip.dir, dl * pip.dir)
			local gap = (want - face + math.pi) % (2 * math.pi) - math.pi
			face += gap * (1 - math.exp(-9 * dt))
			place(a, l, face, math.abs(math.sin(t * 11)) * 0.08)
			if Ring.boxed(shut, pip.s, t) and t - sent > 1.2 then
				sent = t
				api.ask("catch")
			end
		end
		MotorKit.word(`Catch {math.min(round, #Ring.CATCHES)} of {#Ring.CATCHES}. Box Pip in with two shutters`, "#ffd97a")
	else
		-- On his stand's spot, facing whoever comes, engine ticking over.
		place(Halls.PIP.a, Halls.PIP.l, 0, 0.05 + math.abs(math.sin(t * 8)) * 0.06)
	end
	for k, x in shutters do
		local down = Ring.down(shut, k, t)
		if down ~= x.down then
			if down >= 1 and x.down < 1 and x.down >= 0 then
				SandKit.play("rescue-clunk", 0.55, 0.3)
			end
			x.down = down
			-- (Up, it's in its box; the leaf's bottom shows under it.)
			MotorKit.put(x.leaf.tags[`shutter{k}`], x.at * CFrame.new(0, (1 - down) * (SHUT_TOP - 0.6), 0))
			for _, q in x.leaf.tags[`shutter{k}`] do
				q.part.Transparency = if down <= 0 and q.rest.Y > 1 then 1 else 0
				q.part.CanCollide = down > 0.6
			end
		end
		MotorKit.paint(x.housing.tags.lamp, if shut[k] then RED else GREEN)
	end
	for n, q in Ring.PLATES do
		local on = shut[q.shutter] ~= nil
		MotorKit.paint(plates[n].tags[`plate{n}`], if on then GREEN else GOLD, if not going then 0.75 elseif on then 0.1 else 0.15 + 0.35 * (0.5 + 0.5 * math.sin(t * 5)))
	end
end

-- (tools/emulate/motornightrun: its driver looks where Pip is, and what's shut.)
function Chase._look(): (any, any)
	return pip, shut
end

return Chase
