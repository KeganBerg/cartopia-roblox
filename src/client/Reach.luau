--!strict
-- Your hand goes out to what you open, pull, press or pick up. Anything you work with the game's [E] prompt is
-- covered by its word (WORDS); a car's door by client/GetIn, and by client/OtherBoarding for the players you see
-- getting in. Your own arm is moved with the rest of you by client/AvatarMotion; the still copies that stand by a
-- car while it's swapped are moved here.

local ProximityPromptService = game:GetService("ProximityPromptService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ArmReach = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ArmReach"))

local Reach = {}

type Aim = () -> Vector3? -- where the hand goes just now (nil: let go)

local HOLD = 0.22 -- seconds on it
local LONGEST = 8 -- and never longer than this, whatever's held down

-- What a prompt's first word is for it to be something done by hand.
local WORDS: { [string]: boolean } = {}
for _, w in { "Open", "Unlock", "Pull", "Push", "Turn", "Take", "Pick", "Grab", "Set", "Put", "Pry", "Pour", "Light", "Knock", "Insert", "Place", "Hack", "Drill", "Load", "Wind", "Wiggle", "Swap", "Fix", "Launch", "Roll", "Feed", "Shut", "Touch" } do
	WORDS[w] = true
end
-- (Skis on and off, and sitting down at a wheel.)
local NOT: { [string]: boolean } = { ["Take off"] = true, ["Put on"] = true, ["Take the wheel"] = true, ["Open shift"] = true, ["Take the long stair up"] = true }
WORDS["Enter the code"] = true
function Reach.byHand(action: string): boolean
	return not NOT[action] and (WORDS[action] or WORDS[string.match(action, "^%a+") or ""]) == true
end

-- (`rel`: where the hand's going, from the chest: kept once it's let go, or an arm would trail after something
-- you'd run past. `from`: where it was as this began, if it was out already, `s` seconds ago.)
export type Mine = { aim: Aim, t: number, off: number?, side: number?, rel: Vector3?, from: Vector3?, s: number }
-- Your own reach, if there's one (client/AvatarMotion reads it).
Reach.mine = nil :: Mine?

-- Other players', near you (server/Reaches says).
local theirs: { [Player]: Mine } = {}
Reach.theirs = theirs

-- A reach for `aim`, going on from `was`, if they'd one out.
local function after(was: Mine?, aim: Aim): Mine
	-- (One hand does it all: still out from the last, it goes on from as far as it was.)
	local w = if was and was.rel then ArmReach.weight(was.t, was.off) else 0
	if was and w > 0.01 then
		local t = ArmReach.IN * (0.5 - math.sin(math.asin(1 - 2 * math.clamp(w, 0, 1)) / 3))
		return { aim = aim, t = t, off = nil, side = was.side, rel = was.rel, from = was.rel, s = 0 }
	end
	return { aim = aim, t = 0, off = nil, side = nil, rel = nil, from = nil, s = 0 }
end
local function begin(aim: Aim)
	Reach.mine = after(Reach.mine, aim)
end
Reach.begin = begin

-- Another player's hand goes out to `at` for `secs`.
function Reach.theirsTo(p: Player, at: Vector3, secs: number)
	local till = os.clock() + secs
	theirs[p] = after(theirs[p], function()
		return if os.clock() < till then at else nil
	end)
end

-- One frame of `who`'s (nil: your own): how much, where, and with which hand (nil: nothing). `chest` is the upper body's place,
-- `shoulder(side)` where that arm hangs from in it, and `full` whether the right hand has something in it.
function Reach.step(dt: number, chest: CFrame, shoulder: (number) -> Vector3, arm: ArmReach.Arm, full: boolean?, who: Player?): (number?, Vector3, number)
	local m = if who then theirs[who] else Reach.mine
	if not m then
		return nil, Vector3.zero, 1
	end
	m.t += dt
	if m.off then
		m.off += dt
	else
		local at = if m.t > LONGEST then nil else m.aim()
		local hand = at and ArmReach.hand(chest:PointToObjectSpace(at), arm)
		if at and hand then
			m.side = m.side or (if full then -1 else hand)
			m.s += dt
			m.rel = chest:PointToObjectSpace(if m.from then (chest * m.from):Lerp(at, ArmReach.weight(m.s)) else at)
		else
			m.off = 0
		end
	end
	if not m.rel or not m.side or (m.off and m.off > ArmReach.OUT) then
		if who then
			theirs[who] = nil
		else
			Reach.mine = nil
		end
		return nil, Vector3.zero, 1
	end
	return ArmReach.weight(m.t, m.off), m.rel - shoulder(m.side), m.side
end

-- No more of it, at once.
function Reach.drop(p: Player)
	theirs[p] = nil
	if p == Players.LocalPlayer then
		Reach.mine = nil
	end
end

-- Where a prompt is: the nearest of its part to them.
local function placeOf(p: ProximityPrompt): Vector3?
	local on = p.Parent
	if on and on:IsA("Attachment") then
		return on.WorldPosition
	elseif on and on:IsA("BasePart") then
		local cam = workspace.CurrentCamera
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local from = if root and root:IsA("BasePart") then root.Position + Vector3.new(0, 0.7, 0) else if cam then cam.CFrame.Position else on.Position
		local l, h = on.CFrame:PointToObjectSpace(from), on.Size / 2
		return on.CFrame:PointToWorldSpace(Vector3.new(math.clamp(l.X, -h.X, h.X), math.clamp(l.Y, -h.Y, h.Y), math.clamp(l.Z, -h.Z, h.Z)))
	elseif on and on:IsA("Model") then
		return on:GetPivot().Position
	end
	return nil
end

-- The bones of an arm of a still copy of a player.
export type Bones = { chest: BasePart, upper: BasePart, lower: BasePart, hand: BasePart, sAt: Vector3, sU: Vector3, eU: Vector3, eL: Vector3, arm: ArmReach.Arm }
local function att(p: Instance?, name: string): Vector3?
	local a = p and p:FindFirstChild(name)
	return if a and a:IsA("Attachment") then a.Position else nil
end
function Reach.bones(m: Instance, side: number): Bones?
	local s = if side < 0 then "Left" else "Right"
	local chest, upper, lower, hand = m:FindFirstChild("UpperTorso"), m:FindFirstChild(s .. "UpperArm"), m:FindFirstChild(s .. "LowerArm"), m:FindFirstChild(s .. "Hand")
	local sAt, sU, eU, eL, wL = att(chest, s .. "ShoulderRigAttachment"), att(upper, s .. "ShoulderRigAttachment"), att(upper, s .. "ElbowRigAttachment"), att(lower, s .. "ElbowRigAttachment"), att(lower, s .. "WristRigAttachment")
	if not (chest and upper and lower and hand and sAt and sU and eU and eL and wL) then
		return nil
	end
	if not (chest:IsA("BasePart") and upper:IsA("BasePart") and lower:IsA("BasePart") and hand:IsA("BasePart")) then
		return nil
	end
	return {
		chest = chest, upper = upper, lower = lower, hand = hand, sAt = sAt, sU = sU, eU = eU, eL = eL,
		arm = { upper = eU - sU, fore = wL - eL - Vector3.new(0, hand.Size.Y * 0.5, 0) },
	}
end

-- Moves the arm of a still copy `m` of a player (anchored) out to `aim`, as if it had begun at `since` (os.clock()).
-- It stops by itself as the copy goes.
function Reach.figure(m: Model, aim: Aim, since: number)
	local b: Bones? = nil
	local moved: { { part: BasePart, by: string, rest: CFrame } } = {}
	local upperWas, lowerWas = CFrame.identity, CFrame.identity
	local last: Vector3? = nil
	local off: number? = nil
	local watch: RBXScriptConnection
	local function step()
		local at = if off then nil else aim()
		if at then
			last = at
		elseif not off then
			off = os.clock()
		end
		if not m.Parent or not last or (off and os.clock() - off > ArmReach.OUT + 0.1) then
			watch:Disconnect()
			return
		end
		if not b then
			local any = Reach.bones(m, 1)
			local side = any and ArmReach.hand(any.chest.CFrame:PointToObjectSpace(last :: Vector3), any.arm)
			if side and m:FindFirstChild("HubTreat") then
				side = -1 -- (A snack in the other.)
			end
			b = if side then Reach.bones(m, side) else nil
			if not b then
				watch:Disconnect()
				return
			end
			-- (As their own walk had that arm when they were copied, and what's worn on it.)
			upperWas = (b.chest.CFrame * CFrame.new(b.sAt)):ToObjectSpace(b.upper.CFrame * CFrame.new(b.sU))
			lowerWas = (b.upper.CFrame * CFrame.new(b.eU)):ToObjectSpace(b.lower.CFrame * CFrame.new(b.eL))
			table.insert(moved, { part = b.hand, by = b.lower.Name, rest = b.lower.CFrame:ToObjectSpace(b.hand.CFrame) })
			for _, a in m:GetChildren() do
				local h = a:IsA("Accessory") and a:FindFirstChild("Handle")
				local w = h and h:FindFirstChild("AccessoryWeld")
				local to = w and w:IsA("Weld") and w.Part1
				if h and h:IsA("BasePart") and to then
					local on = if to.Name == b.upper.Name then b.upper elseif to.Name == b.lower.Name or to.Name == b.hand.Name then b.lower else nil
					if on then
						table.insert(moved, { part = h, by = on.Name, rest = on.CFrame:ToObjectSpace(h.CFrame) })
					end
				end
			end
		end
		local w = ArmReach.weight(os.clock() - since, if off then os.clock() - off else nil)
		local socket = b.chest.CFrame * CFrame.new(b.sAt)
		local up, fore = ArmReach.solve(b.arm, socket:PointToObjectSpace(last :: Vector3))
		local upper = socket * upperWas:Lerp(up, w) * CFrame.new(-b.sU)
		local lower = upper * CFrame.new(b.eU) * lowerWas:Lerp(fore, w) * CFrame.new(-b.eL)
		local parts: { BasePart }, cfs: { CFrame } = { b.upper, b.lower }, { upper, lower }
		for _, x in moved do
			table.insert(parts, x.part)
			table.insert(cfs, (if x.by == b.upper.Name then upper else lower) * x.rest)
		end
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	watch = RunService.RenderStepped:Connect(step)
	return step
end

function Reach.start()
	local event: UnreliableRemoteEvent? = nil
	task.spawn(function()
		local folder = game:GetService("ReplicatedStorage"):WaitForChild("Cartopia", 60)
		event = folder and folder:WaitForChild("Reached", 60) :: any
		if event then
			event.OnClientEvent:Connect(function(p: Player?, at: Vector3, secs: number)
				-- (Nil: gone from the game already.)
				if p and p.Parent then
					Reach.theirsTo(p, at, secs)
				end
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		theirs[p] = nil
	end)
	-- (Only what your own hand goes out to: near, and in front.)
	local function tell(at: Vector3?, secs: number)
		if event and at then
			event:FireServer(at, secs)
		end
	end
	local held: ProximityPrompt? = nil
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(p: ProximityPrompt)
		if Reach.byHand(p.ActionText) then
			held = p
			begin(function()
				return if held == p and p.Parent then placeOf(p) else nil
			end)
			tell(placeOf(p), p.HoldDuration + HOLD)
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(p: ProximityPrompt)
		if held == p then
			held = nil
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(p: ProximityPrompt)
		-- (One held down has had its reach.)
		if p.HoldDuration > 0 or not Reach.byHand(p.ActionText) then
			return
		end
		-- (Where it was: many put themselves away as they're used.)
		local at, till = placeOf(p), os.clock() + ArmReach.IN + HOLD
		if at then
			begin(function()
				return if os.clock() < till then at else nil
			end)
			tell(at, ArmReach.IN + HOLD)
		end
	end)
end

return Reach
