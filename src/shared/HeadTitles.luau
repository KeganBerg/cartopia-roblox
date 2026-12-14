--!strict
-- The titles over a player's head (aura name, Key Master, hub event winner, Advent Champion,
-- Boss Slayer, Town of the Week) share one tidy stack just above the head, sized in studs so they shrink with
-- distance like the head does instead of floating at a fixed pixel size.

local HeadTitles = {}

-- Bottom to top. A title not in this list isn't moved.
HeadTitles.ORDER = { "AuraName", "KeyMasterTitle", "HubTitle", "AdventTitle", "BossTitle", "SideQuestTitle", "TownTitle" }
-- Studs above the head's centre for the first line (a head is ~1.2 studs tall, so the first
-- line sits ~1.3 studs over the top of it, clear of hats and helmets).
HeadTitles.FIRST = 1.9
-- Studs between lines.
HeadTitles.GAP = 0.7
-- Each line's size in studs.
HeadTitles.WIDTH = 6
HeadTitles.HEIGHT = 0.6
-- Titles hide past this many studs from the camera.
HeadTitles.MAX_DISTANCE = 60

local RANK: { [string]: number } = {}
for i, n in HeadTitles.ORDER do
	RANK[n] = i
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
	for n, y in HeadTitles.layout(names) do
		local g = guis[n]
		g.Size = UDim2.fromScale(HeadTitles.WIDTH, HeadTitles.HEIGHT)
		g.StudsOffset = Vector3.zero
		g.StudsOffsetWorldSpace = Vector3.new(0, y, 0)
		g.MaxDistance = HeadTitles.MAX_DISTANCE
		g.AlwaysOnTop = false
		g.LightInfluence = 0
	end
end

-- Keeps this head's titles stacked as titles come and go. Returns the connections.
function HeadTitles.watch(head: Instance): { RBXScriptConnection }
	HeadTitles.stack(head)
	local function changed(c: Instance)
		if c:IsA("BillboardGui") and RANK[c.Name] then
			HeadTitles.stack(head)
		end
	end
	return {
		head.ChildAdded:Connect(changed),
		head.ChildRemoved:Connect(changed),
	}
end

return HeadTitles
