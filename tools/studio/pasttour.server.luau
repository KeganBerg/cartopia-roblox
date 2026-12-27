--!nocheck
-- Velora 1955's Studio check, server side (tools/studio/pastbuild.py puts it in a throwaway build).
-- Set these on the player from the SERVER:
--   PtIn     true : earns the way through and takes it (no need to drive Route 55)
--   PtFound  a number: the first so many of shared/PastCase KEYS are found (1 "met" .. 14 "home")
--   PtClue   a clue's name (shared/PastPlaces.clue: dottie, reel, tape, safe, aerial, neon ...) : stand there
--   PtAt     "a,b" or "a,b,y" in the town's own numbers : stand there
--   PtToday  route | fence | june | park : stand there today
--   PtSee    true : what a line ahead of them meets, and how see-through
--   PtQuest  true : prints where the quest and its saved flags are
-- And on workspace:
--   PtFind   "words" or "words|min|max" : the sound library's music for them (id, seconds, title, artist)
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Past = require(Shared:WaitForChild("Past"))
local Places = require(Shared:WaitForChild("PastPlaces"))
local Case = require(Shared:WaitForChild("PastCase"))
local Metro = require(Shared:WaitForChild("Metro"))
local Route55 = require(Shared:WaitForChild("Route55"))
local OldTown = require(Shared:WaitForChild("OldTown"))

local function put(player, x, y, z, tx, tz)
	local c = player.Character
	if not c then
		return
	end
	local at = Vector3.new(x, y + 3.4, z)
	player:RequestStreamAroundAsync(at, 6)
	c:PivotTo(if tx then CFrame.lookAt(at, Vector3.new(tx, at.Y, tz)) else CFrame.new(at))
	print("PTOUR at", math.floor(x), math.floor(y), math.floor(z))
end
local function road(s)
	local u, v = Route55.point(s)
	return Metro.toWorld(u, v)
end
local function block(u, v)
	return Metro.toWorld(OldTown.U + u, OldTown.V + v)
end
local TODAY = {
	route = function()
		local x, z = road(Route55.STRAIGHT - 40)
		local tx, tz = road(Route55.STRAIGHT + 40)
		return x, 3, z, tx, tz
	end,
	fence = function()
		local x, z = road(Route55.HOUSE_WALL - 30)
		local tx, tz = road(Route55.HOUSE_WALL + 60)
		return x, 3, z, tx, tz
	end,
	june = function()
		local jx, _, jz = OldTown.june()
		local bx, bz = block(OldTown.BASE.u, OldTown.BASE.v)
		-- (Before her, on the base's side.)
		local d = Vector3.new(bx - jx, 0, bz - jz).Unit * 6
		return jx + d.X, OldTown.LAWN or 3, jz + d.Z, jx, jz
	end,
	park = function()
		local x, y, z = OldTown.home()
		return x, y, z
	end,
}
-- PtSee true: what's in front of them: every part a line from the camera's height meets for 1500
-- studs, and how see-through each is.
local function see(player)
	local c = player.Character
	local from = c:GetPivot() * CFrame.new(0, 6, 0)
	local dir = from.LookVector
	local skip = { c }
	for _ = 1, 8 do
		local p = RaycastParams.new()
		p.FilterType = Enum.RaycastFilterType.Exclude
		p.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(from.Position, dir * 1500, p)
		if not hit then
			break
		end
		print("PTSEE", hit.Instance:GetFullName(), math.floor(hit.Distance), "transparency", if hit.Instance:IsA("BasePart") and hit.Instance ~= workspace.Terrain then hit.Instance.Transparency else "-", hit.Material)
		if hit.Instance == workspace.Terrain then
			break
		end
		table.insert(skip, hit.Instance)
	end
end
local function watch(player)
	local function on(name, f)
		player:GetAttributeChangedSignal(name):Connect(function()
			local v = player:GetAttribute(name)
			if v ~= nil then
				local ok, err = pcall(f, v)
				print("PTOUR", name, v, ok, err or "")
				player:SetAttribute(name, nil)
			end
		end)
	end
	on("PtIn", function()
		_G.P55Trip.won[player.UserId] = os.clock()
		player:SetAttribute("PtGo", os.clock())
	end)
	on("PtFound", function(n)
		local quests = _G.P55Case.opts.sideQuests
		for k, id in Case.KEYS do
			if k <= n then
				quests:mark(player.UserId, `past55.{id}`, 1)
			end
		end
	end)
	on("PtClue", function(what)
		local a, b, y = Places.clue(what)
		assert(a, "no such clue")
		local x, z = Past.toWorld(a, b)
		put(player, x, Past.Y + (y or 0), z)
	end)
	on("PtAt", function(s)
		local t = {}
		for n in string.gmatch(s, "-?[%d%.]+") do
			table.insert(t, tonumber(n))
		end
		local x, z = Past.toWorld(t[1], t[2])
		put(player, x, Past.Y + (t[3] or 0), z)
	end)
	on("PtToday", function(what)
		-- (The ground there first, as every real way there has it.)
		local x, y, z, tx, tz = TODAY[what]()
		pcall(require(game:GetService("ServerScriptService").Server.Landscape).prepare, Vector3.new(x, y, z))
		put(player, x, y, z, tx, tz)
	end)
	on("PtSee", function()
		see(player)
	end)
	on("PtQuest", function()
		local quests = _G.P55Case.opts.sideQuests
		print("PTQUEST", quests:text(player.UserId), "busy:", quests.busy[player.UserId], "loaded:", quests.loaded[player.UserId])
		for k, v in quests.state[player.UserId] or {} do
			if string.sub(k, 1, 6) == "past55" then
				print("PTQUEST", k, v)
			end
		end
	end)
end
-- (What the side quests' prizes answer, and what each needs first.)
task.spawn(function()
	while not (_G.P55Case and _G.P55Case.opts.sideQuests) do
		task.wait(0.5)
	end
	local quests = _G.P55Case.opts.sideQuests
	local pay = quests.pay
	quests.pay = function(userId, q, ...)
		local hooks = require(game:GetService("ServerScriptService").Server.QuestHooks)
		print("PTPAY", q.id, "rolls loaded:", hooks.rolls ~= nil and hooks.rolls:has(userId))
		local got = table.pack(pcall(pay, userId, q, ...))
		print("PTPAY", q.id, "answered:", got[1], got[2])
		if not got[1] then
			error(got[2])
		end
		return table.unpack(got, 2, got.n)
	end
	print("PTPAY ready")
end)
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end

workspace:GetAttributeChangedSignal("PtFind"):Connect(function()
	local words = string.split(workspace:GetAttribute("PtFind") or "", "|")
	if words[1] == "" then
		return
	end
	local ok, err = pcall(function()
		local q = Instance.new("AudioSearchParams")
		q.SearchKeyword = words[1]
		q.MinDuration = tonumber(words[2]) or 60
		q.MaxDuration = tonumber(words[3]) or 400
		local pages = game:GetService("AssetService"):SearchAudio(q)
		for _, a in pages:GetCurrentPage() do
			print(`PTFIND {words[1]}: {a.Id} {a.Duration}s "{a.Title}" by {a.Artist}`)
		end
	end)
	if not ok then
		print("PTFIND failed:", err)
	end
end)
print("PTOUR server ready")
