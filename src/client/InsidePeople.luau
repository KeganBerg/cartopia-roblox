--!strict
-- People inside the city's shops and the towers' floors: whoever serves behind the counter, the
-- customers waiting at it, browsing the shelves or sitting at the tables, office workers at their
-- desks, someone at the piano, runners on the treadmills. They come with the furniture (client/
-- Interiors builds a shop's insides only near it; client/Lifts a floor only while you're on it) and
-- go with it; the spots they take are the furniture's own (shared/Interiors, shared/Floors). Drawn
-- like the townspeople (client/TownLife's figures), posed every frame while near the camera.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any
local Detail = require(script.Parent:WaitForChild("Detail"))
local InView = require(script.Parent:WaitForChild("InView"))
local Knocks = require(script.Parent:WaitForChild("Knocks"))
local PastWear = require(script.Parent:WaitForChild("PastWear")) :: any
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Past = require(Shared:WaitForChild("Past")) :: any

local InsidePeople = {}

local NEAR = 90 -- posed (and shown) this close to the camera
local MOST = 6 -- people in one shop or floor at most
local LEAP = 0.4 -- seconds to jump clear of a stall a car's knocked over
local CLUE_ROOM = 7 -- no sitting this close to one of 1955's clues
local MOST_LOW = 2 -- ... on phones and low graphics

type Who = { fig: any, base: CFrame, role: string, sit: boolean, phase: number, shown: boolean, stall: string?, clear: CFrame?, out: number }
type Group = { model: Instance, people: { Who }, at: Vector3, reach: number }

local groups: { Group } = {}

-- Shops a player is running a shift in (client/Business): their own staff and the customers
-- standing at the counter step out while the player serves their own queue (diners stay seated).
InsidePeople.away = setmetatable({}, { __mode = "k" }) :: { [Instance]: boolean }

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- Sits the local player down on a seat of ours (a seat made on this screen only: if Roblox won't
-- seat them on it, weld them to it as a seat would, and let go when they jump).
local function sitOn(seat: Seat)
	local c = Players.LocalPlayer.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root or hum.SeatPart or hum.Health <= 0 then
		return
	end
	pcall(function()
		seat:Sit(hum)
	end)
	task.wait(0.15)
	if hum.SeatPart == seat or not seat.Parent then
		return
	end
	root.CFrame = seat.CFrame * CFrame.new(0, 1.5, 0)
	local weld = Instance.new("Weld")
	weld.Name = "SeatWeld"
	weld.Part0 = seat
	weld.Part1 = root
	weld.C0 = CFrame.new(0, 0.5 + root.Size.Y / 2, 0)
	weld.Parent = seat
	hum.Sit = true
	local conn: RBXScriptConnection? = nil
	conn = hum:GetPropertyChangedSignal("Sit"):Connect(function()
		if not hum.Sit then
			weld:Destroy()
			if conn then
				conn:Disconnect()
			end
		end
	end)
	seat.Destroying:Connect(function()
		if hum.Sit and not hum.SeatPart then
			hum.Sit = false
		end
	end)
end

-- A place to sit at cf (facing its LookVector), with its Sit button: E to sit, jump to get up.
function InsidePeople.seat(parent: Instance, cf: CFrame, reach: number?): Seat
	local seat = Instance.new("Seat")
	seat.Name = "ChairSeat"
	seat:SetAttribute("Chair", true)
	seat.Size = Vector3.new(1.6, 0.2, 1.6)
	seat.CFrame = cf
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanTouch = false
	seat.CanQuery = false
	seat.Transparency = 1
	seat.Parent = parent
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Sit"
	prompt.ObjectText = ""
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = reach or 5
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt.Triggered:Connect(function()
		sitOn(seat)
	end)
	prompt.Parent = seat
	return seat
end

-- Puts people on some of a shop's or floor's spots (frame: its frame; seed: steady picks).
function InsidePeople.fill(model: Instance, frame: CFrame, spots: { any }, seed: number)
	if not spots or #spots == 0 then
		return
	end
	local most = if Detail.low() then MOST_LOW else MOST
	-- Staff first (one), then the rest in a steady order, each spot taken about half the time.
	local order: { any } = {}
	for _, sp in spots do
		if sp.role == "staff" then
			table.insert(order, sp)
			break
		end
	end
	for i, sp in spots do
		if sp.role ~= "staff" and (sp.keep or hash(seed, i) < 0.55) then
			table.insert(order, sp)
		end
	end
	local taken: { [any]: boolean } = {}
	local people: { Who } = {}
	-- (In the Velora of 1955 everyone's dressed for it: client/PastWear.)
	local past = Past.near(frame.Position.X, frame.Position.Z)
	for i, sp in order do
		-- (Someone of a quest's own stands here: Old Bertil, client/Vale.)
		if sp.dress == "quest" then
			continue
		end
		-- (Someone always there, a clerk at their window, comes on top of the count.)
		if #people >= most and not sp.keep then
			continue
		end
		local p = TownLife.person(`{seed}:{i}:inside`, "", { 0, 0 })
		if p.type == "dog" or p.type == "jogger" then
			p.type = "walker"
		end
		if sp.dress == "work" then
			-- A road worker (shared/Roadworks): hi-vis orange jacket with light trim, a yellow cap.
			p.look.top = "jacket"
			p.look.coat = "#ff7a00"
			p.look.skirt = nil
			p.look.trim = "#e8e8e8"
			p.look.hair = "cap"
			p.look.hat = "#f9b90f"
			p.look.shorts = false
		end
		local fig = if past then PastWear.figure(if sp.role == "staff" then PastWear.staff(model.Name) else PastWear.guest(seed * 7 + i), seed + i, model) else TownLife.figure(p, model)
		for _, x in fig.model:GetDescendants() do
			if x:IsA("BasePart") then
				x.CanCollide = false
				x.CanTouch = false
				x.CanQuery = false
				x.CastShadow = false
			end
		end
		taken[sp] = true
		local sit = sp.seat ~= nil and sp.role ~= "run"
		-- Seated: hips just on the seat; on a treadmill: feet on its belt.
		local y = if sit then sp.seat + 0.25 - TownLife.SIT_HIP * fig.k elseif sp.role == "run" then sp.seat or 0 else sp.y or 0
		table.insert(people, {
			fig = fig,
			base = frame * CFrame.new(sp.a, y, sp.b) * CFrame.Angles(0, sp.turn, 0),
			role = sp.role,
			sit = sit,
			phase = hash(seed, 100 + i) * 20,
			shown = true,
			-- (At a stall a car can knock over, shared/Metro: where they jump clear to.)
			stall = sp.stall,
			clear = if sp.leap then frame * CFrame.new(sp.a + sp.leap[1], y, sp.b + sp.leap[2]) * CFrame.Angles(0, sp.turn, 0) else nil,
			out = 0,
		})
	end
	if #people > 0 then
		-- (A city block's sellers and road workers stand out at its kerbs, far from its middle.)
		local reach = 0
		for _, w in people do
			reach = math.max(reach, (w.base.Position - frame.Position).Magnitude)
		end
		table.insert(groups, { model = model, people = people, at = frame.Position, reach = reach })
	end
	-- The seats nobody's in are yours: E to sit, jump to get up.
	-- (Not the stools at one of 1955's clues, whose own button must be the one that shows: shared/PastPlaces.)
	local clues: { Vector3 } = {}
	if past then
		local Places = require(Shared:WaitForChild("PastPlaces")) :: any
		for what in Places.CLUE_ROOMS do
			local a, b, y = Places.clue(what)
			if a then
				local x, z = Past.toWorld(a, b)
				table.insert(clues, Vector3.new(x, Past.Y + (y or 0), z))
			end
		end
	end
	local function atClue(sp: any): boolean
		local at = frame * Vector3.new(sp.a, sp.seat, sp.b)
		for _, c in clues do
			if (c - at).Magnitude < CLUE_ROOM then
				return true
			end
		end
		return false
	end
	local made = 0
	for _, sp in spots do
		if made < 14 and sp.seat and sp.role ~= "run" and not taken[sp] and not atClue(sp) then
			made += 1
			-- (A seat faces its LookVector: the spot's way, half a turn round from its own +z.)
			InsidePeople.seat(model, frame * CFrame.new(sp.a, sp.seat - 0.1, sp.b) * CFrame.Angles(0, sp.turn + math.pi, 0))
		end
	end
end

-- Where someone stands this frame: on their spot, or clear of their stall while it's knocked over
-- (client/Knocks), a hop between the two.
local function standAt(w: Who, dt: number): CFrame
	local clear = w.clear
	if not clear or not w.stall then
		return w.base
	end
	w.out = math.clamp(w.out + (if Knocks.down(w.stall) then dt else -dt) / LEAP, 0, 1)
	if w.out == 0 then
		return w.base
	end
	return w.base:Lerp(clear, w.out) + Vector3.new(0, math.sin(w.out * math.pi) * 1.5, 0)
end

local LEGS_SIT = { { -math.pi / 2, math.pi / 2 }, { -math.pi / 2, math.pi / 2 } }
local LEGS_STAND = { { 0, 0 }, { 0, 0 } }

local function poseOf(w: Who, t: number): any
	local k = t + w.phase
	local arms = {}
	local legs = if w.sit then LEGS_SIT else LEGS_STAND
	local look = math.sin(k * 0.45) * 0.4
	local lean = 0
	if w.role == "work" or w.role == "play" then
		-- Hands out on the keys, tapping.
		local tap = if w.role == "play" then 0.18 else 0.05
		for i, s in { -1, 1 } do
			arms[i] = CFrame.Angles(-1.15 + math.sin(k * (if w.role == "play" then 9 else 14) + i) * tap, 0, 0) * CFrame.Angles(0, 0, -s * 0.15)
		end
		look = math.sin(k * 0.3) * 0.12
		lean = 0.12
	elseif w.role == "dig" then
		-- Bent over the hole, both hands down on a spade, digging and lifting in a slow rhythm.
		local dig = math.max(0, math.sin(k * 1.4))
		for i, s in { -1, 1 } do
			arms[i] = CFrame.Angles(-0.7 - dig * 0.55, 0, 0) * CFrame.Angles(0, 0, s * 0.12)
		end
		look = 0
		lean = 0.22 + dig * 0.18
	elseif w.role == "run" then
		local stride = k * 9
		local swing = math.sin(stride) * 0.85
		legs = {}
		for i, s in { -1, 1 } do
			legs[i] = { swing * s, math.max(0, math.cos(stride) * s) * 1.1 }
			arms[i] = CFrame.Angles(-swing * s * 1.1, 0, 0) * CFrame.Angles(0, 0, s * 0.1)
		end
		look = 0
		lean = 0.16
	elseif w.sit then
		-- Hands in the lap, now and then one up (a cup, a fork).
		local lift = math.max(0, math.sin(k * 0.6)) ^ 6 * 0.9
		arms[1] = CFrame.Angles(-0.45, 0, 0) * CFrame.Angles(0, 0, -0.1)
		arms[2] = CFrame.Angles(-0.45 - lift, 0, 0) * CFrame.Angles(0, 0, 0.1)
	else
		-- Standing: arms down, a hand now and then to the shelf or the till.
		local reach = math.max(0, math.sin(k * 0.5)) ^ 8 * 0.8
		arms[1] = CFrame.Angles(0, 0, -0.1)
		arms[2] = CFrame.Angles(-reach, 0, 0) * CFrame.Angles(0, 0, 0.1)
	end
	if w.out > 0 then
		-- Jumping clear: both hands thrown up, coming down again after.
		local up = math.sin(math.min(w.out, 1) * math.pi * 0.5) * (if w.out < 1 then 1 else 0.35)
		for i, s in { -1, 1 } do
			arms[i] = CFrame.Angles(-2.3 * up, 0, 0) * CFrame.Angles(0, 0, s * 0.15)
		end
	end
	return {
		hip = if w.sit then TownLife.SIT_HIP else TownLife.LEG,
		lean = lean,
		twist = 0,
		nod = if w.role == "work" then 0.15 else 0,
		look = look,
		legs = legs,
		arms = arms,
	}
end

-- Everyone posed once where they are, for a picture (tools/emulate).
function InsidePeople.once(eye: Vector3)
	local list: { BasePart }, cfs: { CFrame } = {}, {}
	for _, g in groups do
		for _, w in g.people do
			TownLife.pose(w.fig, w.base, poseOf(w, 3), eye, list, cfs)
		end
	end
	for i, p in list do
		p.CFrame = cfs[i]
	end
end

function InsidePeople.start()
	RunService.RenderStepped:Connect(function(dt)
		if #groups == 0 then
			return
		end
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local eye = cam.CFrame.Position
		local t = os.clock()
		local see = InView.now()
		local list: { BasePart } = {}
		local cfs: { CFrame } = {}
		for gi = #groups, 1, -1 do
			local g = groups[gi]
			if not g.model.Parent then
				-- (Its shop or floor is gone, and they with it.)
				table.remove(groups, gi)
				continue
			end
			local near = (g.at - eye).Magnitude < NEAR + 40 + g.reach
			local away = InsidePeople.away[g.model] == true
			for _, w in g.people do
				if near and not (away and not w.sit) and (w.base.Position - eye).Magnitude < NEAR then
					-- (They stay on their spot: out of view, they just hold still.)
					if not w.shown or see(w.base.Position, 6 + InView.SHADOW) then
						TownLife.pose(w.fig, standAt(w, dt), poseOf(w, t), eye, list, cfs)
						w.shown = true
					end
				elseif w.shown then
					TownLife.hideFigure(w.fig, list, cfs)
					w.shown = false
				end
			end
		end
		if #list > 0 then
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return InsidePeople
