--!strict
-- The titles over a player's head (aura name, Key Master, hub event winner, Advent Champion,
-- Boss Slayer, Town of the Week, the Daily Rewards streak titles) share one tidy stack just above the head, sized in studs so they shrink with
-- distance like the head does instead of floating at a fixed pixel size.

local HeadTitles = {}

-- Bottom to top. A title not in this list isn't moved.
HeadTitles.ORDER = { "CrewTag", "CrewTitle", "AuraName", "KeyMasterTitle", "HubTitle", "AdventTitle", "BossTitle", "SideQuestTitle", "TownTitle", "EventTitle", "HomeTitle", "StreakTitle", "ChaseTitle", "JobTitle", "HeistTitle", "TrackTitle", "NightTitle", "SpeedTitle", "LeapTitle", "RushTitle", "KingTitle", "LavaTitle", "MayorTitle" }
-- The event trophy a player shows off (client/EventBadges) floats over the whole stack, this
-- many studs square.
HeadTitles.TOP = "EventTrophy"
HeadTitles.TOP_SIZE = 1.8
-- Studs above the head's centre for the first line (a head is ~1.2 studs tall, so the first
-- line sits ~1.3 studs over the top of it, clear of hats and helmets).
HeadTitles.FIRST = 1.9
-- Studs between lines.
HeadTitles.GAP = 0.7
-- How far the stack lifts over a car wearing a job's roof sign or parcel rack (studs).
HeadTitles.ROOF_LIFT = 1.8
-- Each line's size in studs.
HeadTitles.WIDTH = 6
HeadTitles.HEIGHT = 0.6
-- Titles hide past this many studs from the camera.
HeadTitles.MAX_DISTANCE = 60

-- Which titles a player shows (Menu > Settings > Head title, kept by server/Prefs): their
-- "HeadTitle" attribute. "all" (or unset): every title they've earned; "none": no titles and no
-- trophy over their head; a name from ORDER: only that one, like equipping a title (if they no
-- longer have it, every title shows again). Everyone sees the same, as it's an attribute.
HeadTitles.ATTR = "HeadTitle"
-- On a character that's hidden on this screen (inside a car it isn't really driving: client/MineCart):
-- no titles and no aura about it.
HeadTitles.UNSEEN = "Unseen"
-- Set on a character, on this screen only, while they stand reading something their titles would hang
-- in front of (client/GemRush's board): kept there, only not drawn.
HeadTitles.ASIDE = "TitlesAside"

local RANK: { [string]: number } = {}
for i, n in HeadTitles.ORDER do
	RANK[n] = i
end

-- A HeadTitle choice made safe: "all", "none" or a known title name.
function HeadTitles.clean(choice: any): string
	if choice == "none" or (type(choice) == "string" and RANK[choice] ~= nil) then
		return choice
	end
	return "all"
end

-- Which of the titles present show for this choice.
function HeadTitles.shown(present: { string }, choice: any): { [string]: boolean }
	local c = HeadTitles.clean(choice)
	local out = {}
	if c == "none" then
		return out
	end
	local only = c ~= "all" and table.find(present, c) ~= nil
	for _, n in present do
		-- (Their crew's tag isn't a title they picked: it stays beside any one.)
		if RANK[n] and (not only or n == c or n == "CrewTag") then
			out[n] = true
		end
	end
	return out
end

-- The HeadTitle choice of the player whose head this is.
local function choiceOf(head: Instance): any
	local char = head.Parent
	if not char then
		return nil
	end
	local ok, player = pcall(function()
		return game:GetService("Players"):GetPlayerFromCharacter(char)
	end)
	if ok and player then
		return player:GetAttribute(HeadTitles.ATTR)
	end
	return nil
end

-- Height over the head's centre for each title present, lowest-ranked first.
function HeadTitles.layout(present: { string }): { [string]: number }
	local list = {}
	for _, n in present do
		if RANK[n] then
			table.insert(list, n)
		end
	end
	table.sort(list, function(a, b)
		return RANK[a] < RANK[b]
	end)
	local out = {}
	for i, n in list do
		out[n] = HeadTitles.FIRST + (i - 1) * HeadTitles.GAP
	end
	return out
end

-- Where the head sits on the avatar's root at rest (no animation playing), walking the rig's
-- joints from the head down to the root. A joint is a Motor6D (C0/C1) or, on rigs with Roblox's
-- Avatar Joint Upgrade (every R15 game from Feb 2027, and already in Studio), an
-- AnimationConstraint (its two attachments). If the joints can't be followed, the head's spot on
-- the root right now, measured once (a still offset, so the titles can't bob with it either).
type Joint = { part0: BasePart, part1: BasePart, rest: CFrame }

local function joints(char: Instance): { Joint }
	local out: { Joint } = {}
	for _, d in char:GetDescendants() do
		if d:IsA("Motor6D") then
			if d.Part0 and d.Part1 then
				table.insert(out, { part0 = d.Part0, part1 = d.Part1, rest = d.C0 * d.C1:Inverse() })
			end
		elseif d:IsA("AnimationConstraint") then
			local a0, a1 = d.Attachment0, d.Attachment1
			local p0 = a0 and a0.Parent
			local p1 = a1 and a1.Parent
			if a0 and a1 and p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") then
				table.insert(out, { part0 = p0, part1 = p1, rest = a0.CFrame * a1.CFrame:Inverse() })
			end
		end
	end
	return out
end

local function restOnRoot(head: BasePart, root: BasePart): Vector3?
	local char = head.Parent
	if not char then
		return nil
	end
	local list = joints(char)
	local cf = CFrame.identity
	local part: BasePart = head
	for _ = 1, 8 do
		if part == root then
			return cf.Position
		end
		local joint: Joint? = nil
		for _, j in list do
			if j.part1 == part then
				joint = j
				break
			end
		end
		if not joint then
			break
		end
		cf = joint.rest * cf
		part = joint.part0
	end
	return root.CFrame:PointToObjectSpace(head.Position)
end

-- The local player's own title mount while they drive (client/CarDrive): an invisible part that
-- the car's drawing step moves to the root's pose each frame, in step with the drawn car and the
-- chase camera. Hung on the root itself, the titles were drawn where the engine draws the root,
-- which can be a physics step away from where the script drew the car and placed the camera
-- (high frame rates step physics less often than frames), so they shook over the car.
local mount: { char: Instance, part: BasePart }? = nil

-- While a player drives, their hidden avatar keeps playing its run animation inside the car, so
-- the head bobs and sways; titles hung on the head then bounce about over the car. So while
-- driving the stack hangs on the root instead (welded rigidly to the car), at the head's resting
-- height, and stays perfectly still over the car. Returns the root and the head's rest offset.
local function driveMount(head: Instance): (BasePart?, Vector3?)
	local char = head.Parent
	if not head:IsA("BasePart") or not char or not char:FindFirstChild("Car") then
		return nil, nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil, nil
	end
	local rest = restOnRoot(head, root)
	if not rest then
		return nil, nil
	end
	if mount and mount.char == char and mount.part.Parent then
		return mount.part, rest
	end
	return root, rest
end

-- Lays out every known title on this head.
function HeadTitles.stack(head: Instance)
	local guis: { [string]: BillboardGui } = {}
	local names = {}
	for _, c in head:GetChildren() do
		if c:IsA("BillboardGui") and RANK[c.Name] and not guis[c.Name] then
			guis[c.Name] = c
			table.insert(names, c.Name)
		end
	end
	local root, rest = driveMount(head)
	-- On a job shift the car wears a TAXI sign or a parcel rack (server/TaxiRank): the stack
	-- rides above it, not through it.
	if root and rest then
		local carModel = head.Parent and head.Parent:FindFirstChild("Car")
		if carModel and (carModel:FindFirstChild("CourierRack") or carModel:FindFirstChild("TaxiSign")) then
			rest += Vector3.new(0, HeadTitles.ROOF_LIFT, 0)
		end
	end
	local char = head.Parent
	local choice = if char and char:GetAttribute(HeadTitles.UNSEEN) then "none" else choiceOf(head)
	local shown = HeadTitles.shown(names, choice)
	local far = if char and char:GetAttribute(HeadTitles.ASIDE) then 0.1 else HeadTitles.MAX_DISTANCE
	local showing = {}
	for _, n in names do
		guis[n].Enabled = shown[n] == true
		if shown[n] then
			table.insert(showing, n)
		end
	end
	local highest = HeadTitles.FIRST - HeadTitles.GAP
	for n, y in HeadTitles.layout(showing) do
		highest = math.max(highest, y)
		local g = guis[n]
		g.Size = UDim2.fromScale(HeadTitles.WIDTH, HeadTitles.HEIGHT)
		g.StudsOffset = Vector3.zero
		if root and rest then
			g.Adornee = root
			g.StudsOffsetWorldSpace = rest + Vector3.new(0, y, 0)
		else
			if g.Adornee then
				g.Adornee = head -- back on the head (same as no adornee: it's parented there)
			end
			g.StudsOffsetWorldSpace = Vector3.new(0, y, 0)
		end
		g.MaxDistance = far
		g.AlwaysOnTop = false
		g.LightInfluence = 0
	end
	local top = head:FindFirstChild(HeadTitles.TOP)
	if top and top:IsA("BillboardGui") then
		top.Enabled = HeadTitles.clean(choice) ~= "none"
		top.Size = UDim2.fromScale(HeadTitles.TOP_SIZE, HeadTitles.TOP_SIZE)
		top.StudsOffset = Vector3.zero
		local y = highest + HeadTitles.HEIGHT / 2 + 0.1 + HeadTitles.TOP_SIZE / 2
		if root and rest then
			top.Adornee = root
			top.StudsOffsetWorldSpace = rest + Vector3.new(0, y, 0)
		else
			if top.Adornee then
				top.Adornee = head
			end
			top.StudsOffsetWorldSpace = Vector3.new(0, y, 0)
		end
		top.MaxDistance = far
		top.AlwaysOnTop = false
		top.LightInfluence = 0
	end
end

-- Sets (or clears, part nil) the part the local player's titles hang on while they drive; it must
-- sit exactly where the root is drawn. Restacks that player's titles.
function HeadTitles.setMount(char: Instance, part: BasePart?)
	if part then
		mount = { char = char, part = part }
	elseif mount and mount.char == char then
		mount = nil
	else
		return
	end
	local head = char:FindFirstChild("Head")
	if head then
		HeadTitles.stack(head)
	end
end

-- That part, for whatever else rides along with the drawn car (client/Auras); nil when it's not set.
function HeadTitles.mountOf(char: Instance?): BasePart?
	return if mount and mount.char == char and mount.part.Parent then mount.part else nil
end

-- Keeps this head's titles stacked as titles come and go. Returns the connections.
function HeadTitles.watch(head: Instance): { RBXScriptConnection }
	HeadTitles.stack(head)
	local function changed(c: Instance)
		if c:IsA("BillboardGui") and (RANK[c.Name] or c.Name == HeadTitles.TOP) then
			HeadTitles.stack(head)
		end
	end
	-- Getting in or out of the car moves the stack between the head and the car; a roof sign or
	-- rack coming or going on it lifts or drops the stack.
	local roofConns: { RBXScriptConnection } = {}
	local function roof(c: Instance)
		if c.Name == "CourierRack" or c.Name == "TaxiSign" then
			HeadTitles.stack(head)
		end
	end
	local function car(c: Instance)
		if c.Name == "Car" then
			for _, k in roofConns do
				k:Disconnect()
			end
			table.clear(roofConns)
			if c.Parent then
				table.insert(roofConns, c.ChildAdded:Connect(roof))
				table.insert(roofConns, c.ChildRemoved:Connect(roof))
			end
			HeadTitles.stack(head)
		end
	end
	local list = {
		head.ChildAdded:Connect(changed),
		head.ChildRemoved:Connect(changed),
	}
	local char = head.Parent
	if char then
		table.insert(list, char.ChildAdded:Connect(car))
		table.insert(list, char.ChildRemoved:Connect(car))
		for _, name in { HeadTitles.UNSEEN, HeadTitles.ASIDE } do
			table.insert(list, char:GetAttributeChangedSignal(name):Connect(function()
				HeadTitles.stack(head)
			end))
		end
		local inCar = char:FindFirstChild("Car")
		if inCar then
			car(inCar)
		end
		-- Picking a title (or none) in Settings restacks at once.
		local ok, player = pcall(function()
			return game:GetService("Players"):GetPlayerFromCharacter(char)
		end)
		if ok and player then
			local pick: RBXScriptConnection
			pick = player:GetAttributeChangedSignal(HeadTitles.ATTR):Connect(function()
				-- (A head from an old life: let go of it.)
				if not head.Parent or not char.Parent then
					pick:Disconnect()
					return
				end
				HeadTitles.stack(head)
			end)
			table.insert(list, pick)
		end
	end
	return list
end

return HeadTitles
