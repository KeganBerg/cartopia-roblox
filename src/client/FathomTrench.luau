--!strict
-- The Trench on this player's client (shared/FathomTrench has the maze and the rules): the way down
-- from the cave by the promenade, their own maze built round them, the horn that lights its walls,
-- the tick that says how near the brass gear is, and the way back up.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fathom = require(Shared:WaitForChild("Fathom")) :: any
local F = require(Shared:WaitForChild("FathomKit")) :: any
local Trench = require(Shared:WaitForChild("FathomTrench")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local FathomClient = require(script.Parent:WaitForChild("Fathom")) :: any
local FathomGears = require(script.Parent:WaitForChild("FathomGears")) :: any
local PlaceBanner = require(script.Parent:WaitForChild("PlaceBanner")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any

local FathomTrench = {}
local player = Players.LocalPlayer
local MOUTH = 13 -- how near the cave's middle takes them down
local OUT = { a = Fathom.TRENCH.a + 34, b = Fathom.TRENCH.b - 34, yaw = -math.pi / 4 } -- back out, nose to the promenade
local LOOK = {
	ambient = "#121d24",
	exposure = 0,
	fog = "#02090c",
	from = 14,
	to = 150,
}
FathomTrench.LOOK = LOOK

type Line = { part: BasePart, at: Vector3, on: number }
type Set = {
	folder: Folder,
	maze: any,
	y: number,
	lines: { Line },
	lamp: PointLight,
	car: PointLight?,
	gear: any,
	horn: { at: Vector3, t: number }?,
	held: boolean,
	ticked: number,
	empty: number,
}
local set: Set? = nil
local warned = -10

local function town(a: number, y: number, b: number): Vector3
	local x, z = Fathom.toWorld(a, b)
	return Vector3.new(x, Fathom.Y + y, z)
end

local hint: GuiObject? = nil -- how the horn works, while it is on screen
local function leave()
	local s = set
	if hint then
		hint:Destroy()
		hint = nil
	end
	set = nil
	FathomClient.room = nil
	player:SetAttribute("LabAction", nil :: any)
	if s then
		s.folder:Destroy()
		if s.car then
			s.car:Destroy()
		end
	end
end

local function slab(f: Instance, name: string, at: Vector3, size: Vector3, colour: string)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Slate
	p.Color = Color3.fromHex(colour)
	p.Size = size
	p.CFrame = CFrame.new(at)
	p.Parent = f
end

-- Built whole before they land in it.
local function build(): Set
	local m = Trench.maze(player.UserId)
	local y = Trench.floor(player.UserId)
	local f = Instance.new("Folder")
	f.Name = "FathomTrench"
	f.Parent = workspace
	local wide = Trench.N * Trench.CELL
	local ca, cb = Trench.A0 + wide / 2, Trench.B0 + wide / 2
	slab(f, "TrenchFloor", town(ca, y - 2, cb), Vector3.new(wide + 20, 4, wide + 20), "#26363b")
	slab(f, "TrenchRoof", town(ca, y + Trench.HIGH + 2, cb), Vector3.new(wide + 20, 4, wide + 20), "#16242a")
	local s: Set = { folder = f, maze = m, y = y, lines = {}, lamp = nil :: any, car = nil, gear = nil, horn = nil, held = true, ticked = 0, empty = -10 }
	for i, w in Trench.walls(m) do
		local frame = CFrame.new(town(w.a, y, w.b)) * CFrame.Angles(0, if w.turned then math.pi / 2 else 0, 0)
		for _, b in SandKit.parts(Trench.wall(i), frame, f) do
			if b.tag == "line" then
				b.part.Transparency = 1
				table.insert(s.lines, { part = b.part, at = town(w.a, y, w.b), on = 0 })
			end
		end
	end
	for i, e in Trench.ends(m) do
		local a, b = Trench.at(e.cell)
		SandKit.parts(Trench.end_(i), CFrame.new(town(a, y, b)) * CFrame.Angles(0, math.atan2(-Trench.STEP[e.way][1], -Trench.STEP[e.way][2]), 0), f)
	end
	local sa, sb = Trench.at(m.start)
	SandKit.parts(Trench.landing(), CFrame.new(town(sa, y, sb)), f)
	local up = town(sa, y + 4, sb)
	local way = SandKit.prompt(SandKit.anchor(f, "WayUp", up.X, up.Y, up.Z), "Go", "Back up", 15, 0.4)
	way.UIOffset = Vector2.new(0, 110) -- (over the car, not on it)
	way.Triggered:Connect(function()
		FathomClient.lift(OUT)
	end)
	for _, c in { m.start, m.air[1], m.air[2] } do
		local a, b = Trench.at(c)
		if c ~= m.start then
			local vent: { any } = {}
			F.vent(vent, 0, 0, 0)
			SandKit.parts(vent, CFrame.new(town(a, y, b)), f)
		end
		local at = town(a, y + 0.4, b)
		local from = SandKit.anchor(f, "VentBubbles", at.X, at.Y, at.Z)
		from.Size = Vector3.new(8, 0.4, 8)
		FathomClient.bubbles(from, 26, 20, 6)
	end
	local ga, gb = Trench.at(m.gear)
	SandKit.parts(Trench.gearStand(), CFrame.new(town(ga, y, gb)), f)
	s.gear = FathomGears.stand(f, "trench", town(ga, y + 5.4, gb), OUT)
	-- (The ring of sound's own light, at the car as it goes.)
	s.lamp = SandKit.glow(SandKit.anchor(f, "HornGlow", up.X, up.Y, up.Z), Trench.LINE, 60, 0)
	return s
end

-- The bubbles (a, b) is over, as a cell.
local function vent(a: number, b: number): { id: string }?
	local s = set
	if s then
		for _, c in { s.maze.start, s.maze.air[1], s.maze.air[2] } do
			local va, vb = Trench.at(c)
			if (a - va) ^ 2 + (b - vb) ^ 2 < Fathom.VENT_REACH ^ 2 then
				return { id = `trench{c}` }
			end
		end
	end
	return nil
end
local function rest(id: string?): any
	local s = set :: Set
	local cell = s.maze.start
	for _, c in s.maze.air do
		if id == `trench{c}` then
			cell = c
		end
	end
	local a, b = Trench.at(cell)
	return { a = a, y = s.y, b = b, yaw = Trench.facing(s.maze, cell), room = true }
end

local function down()
	local yes = FathomClient.lift({ a = 0, b = 0, yaw = 0 }, nil, false, function(): any
		local s = build()
		set = s
		FathomClient.room = { vent = vent, rest = rest, look = LOOK, low = s.y - 14, leave = leave }
		player:SetAttribute("LabAction", "HORN")
		return rest(nil)
	end)
	if yes then
		task.delay(1.6, function()
			PlaceBanner.show("The Trench", "Sound your horn to see", "📯", true)
		end)
		task.delay(6, function()
			if set then
				local touch = UserInputService.TouchEnabled
				local pad = UserInputService.GamepadEnabled and not touch and not UserInputService.KeyboardEnabled
				hint = SandKit.toast(if touch then "Tap HORN to light the walls. Each one uses 4 seconds of air" elseif pad then "R1 sounds the horn and lights the walls. Each one uses 4 seconds of air" else "SPACE sounds the horn and lights the walls. Each one uses 4 seconds of air")
			end
		end)
	end
end

local clock = 0
local function step(dt: number)
	clock += dt
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or player:GetAttribute("InFathom") ~= true then
		return
	end
	local a, b = Fathom.toTown(root.Position.X, root.Position.Z)
	local s = set
	if not s then
		if not FathomClient.busy() and math.abs(root.Position.Y - Fathom.Y) < 14 and (a - Fathom.TRENCH.a) ^ 2 + (b - Fathom.TRENCH.b) ^ 2 < MOUTH ^ 2 then
			if player:GetAttribute("Driving") == true then
				down()
			elseif clock - warned > 6 then
				warned = clock
				SandKit.toast("It's pitch black down there. Bring your car 🚗")
			end
		end
		return
	end
	local now = clock
	FathomGears.step(s.gear, now)
	if not s.car or s.car.Parent ~= root then
		if s.car then
			s.car:Destroy()
		end
		s.car = SandKit.glow(root, "#cfe9ff", 30, 0.9)
	end
	-- The horn.
	local held = player:GetAttribute("Driving") == true and CarDrive.action()
	if held and not s.held and not FathomClient.busy() and (not s.horn or now - s.horn.t > Trench.WAIT) then
		if FathomClient.air() > Trench.COST + 1 then
			FathomClient.spend(Trench.COST)
			s.horn = { at = root.Position, t = now }
			SandKit.play("horn", 0.62, 0.3)
		elseif now - s.empty > 5 then
			s.empty = now
			SandKit.toast("Not enough air left for the horn")
		end
	end
	s.held = held
	local h = s.horn
	for _, l in s.lines do
		local on = if h then math.floor(Trench.bright((l.at - h.at).Magnitude, now - h.t) * 20 + 0.5) / 20 else 0
		if on ~= l.on then
			l.on = on
			l.part.Transparency = 1 - on
		end
	end
	if h then
		local t = now - h.t
		local k = math.clamp(1 - t / (Trench.SHOW * 0.8), 0, 1)
		;(s.lamp.Parent :: BasePart).CFrame = CFrame.new(h.at + Vector3.new(0, 5, 0))
		s.lamp.Brightness = 2.2 * k * math.min(1, t / 0.12)
	end
	-- The tick.
	local cell = Trench.cell(a, b)
	local state = Fathom.decode(player:GetAttribute("FathomState"))
	if cell and not state.gears.trench and not FathomClient.busy() then
		local every, loud, pitch = Trench.tick(s.maze.far[cell])
		if now - s.ticked > every then
			s.ticked = now
			SandKit.play("rescue-tick", pitch, loud)
		end
	end
end

function FathomTrench.start()
	if not Fathom.OPEN then
		return
	end
	player:GetAttributeChangedSignal("InFathom"):Connect(function()
		if player:GetAttribute("InFathom") ~= true and set then
			leave()
		end
	end)
	RunService.Heartbeat:Connect(step)
end

return FathomTrench
