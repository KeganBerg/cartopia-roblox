--!strict
-- Runs first on every client (ReplicatedFirst) and keeps the game covered (LoadingScreen) until
-- everything the player will see has arrived, so nobody sees the town pop in piece by piece:
--   1. the place itself (game.Loaded)
--   2. the server's 3D shapes (it sets ShapesLoaded / ShapesTotal on Workspace as they come in)
--   3. the player's own town, drawn by the server (their TownReady attribute); or, in a new server, the shared world's hub where they pick a plot first
--      (NeedsPlot: their town is built once they've claimed one, see client/Popups/Claim). The
--      plot map has no 3D shapes in it, so a player picking doesn't wait for them (2) here: a
--      server that's just started keeps loading them while they pick.
--   4. the town's parts streamed to this client, and the countryside drawn round it
--   5. every mesh, texture and picture in view, downloaded (ContentProvider:PreloadAsync). Only
--      what's in view: the whole mesh library is thousands of meshes, most of them never seen
--      from the town, and waiting for all of it kept phones on this screen for minutes.
-- Then the player's car drives off and it fades away. If something never arrives it still lifts
-- after MAX seconds. Not waited for: the shop's model library (every car and building, a big
-- download that kept players here; the shop's pictures fill in once it's in, client/Thumb), and
-- any download past PRELOAD seconds (what's left pops in while they play).

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")

local MAX = 40 -- seconds before the cover lifts whatever is still missing
local PRELOAD = 8 -- seconds the downloads in step 5 may take
local LABEL = "Loading your town…" -- the web's words; the bar shows how far along it is

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
-- Sideways only, from the very first frame. Phones joined still upright from the Roblox app and
-- drew the loading screen tall until StarterGui's setting caught up; the game is laid out for a
-- phone on its side, as every popular Roblox game is.
playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
local LoadingScreen = require(script.Parent:WaitForChild("LoadingScreen"))
-- The server looks up each picture's own image id when the upload gave a decal's (see
-- server/Splash) and shares it as a Workspace attribute.
local screen = LoadingScreen.new(playerGui, {
	content = function(id: number): (string, boolean?)
		local image = workspace:GetAttribute(`Splash{id}`) :: string?
		if image then
			return image, true
		end
		return `rbxassetid://{id}`, false
	end,
})
ReplicatedFirst:RemoveDefaultLoadingScreen()
-- Set true once the player's town is drawn: what's round the towns is built then, still behind
-- this screen (client/init.client's LATE list).
workspace:SetAttribute("TownDrawn", false)
-- The server finds hundreds of them, often several a frame: the screen catches up once a frame.
local refreshing = false
workspace.AttributeChanged:Connect(function(name)
	if string.sub(name, 1, 6) == "Splash" and not refreshing then
		refreshing = true
		task.defer(function()
			refreshing = false
			screen:refreshImages()
		end)
	end
end)

-- The town's time of day, worked out as the web's loading screen does (from game/clock.ts: the
-- 20-minute day, eased), so the screen is right from its first frame.
do
	local m = (DateTime.now().UnixTimestampMillis % 1200000) / 1200000
	local d = math.abs(m + 0.05 * math.sin(2 * math.pi * m) - 0.5)
	local x = math.clamp((0.3 - d) / 0.2, 0, 1)
	local n = x * x * (3 - 2 * x)
	screen:setTime(if n > 0.7 then "night" elseif n > 0.08 then "dusk" else "day")
end

-- The player's race car, which the server names as soon as their save is open; the Hot Shot if
-- it hasn't after a few seconds.
local function useCar()
	screen:setCar(player:GetAttribute("SplashCar") :: string?, player:GetAttribute("SplashPaint") :: string?)
end
player:GetAttributeChangedSignal("SplashCar"):Connect(useCar)
task.delay(4, function()
	if not screen.model then
		useCar()
	end
end)
if player:GetAttribute("SplashCar") then
	useCar()
end
-- Friends already playing Cartopia (in any server), shown with their heads.
task.spawn(function()
	local ok, online = pcall(player.GetFriendsOnline, player, 50)
	if not ok or type(online) ~= "table" then
		return
	end
	local here: { LoadingScreen.Friend } = {}
	for _, f in online do
		-- (PlaceId is the place they are in; GameId there is their server's JobId.)
		if f.PlaceId == game.PlaceId and type(f.VisitorId) == "number" then
			table.insert(here, { userId = f.VisitorId, name = f.DisplayName or f.UserName or "A friend" })
		end
	end
	if #here > 0 then
		screen:setFriends(here)
	end
end)
-- Its own pictures first, so they're up while everything else loads.
task.spawn(function()
	pcall(ContentProvider.PreloadAsync, ContentProvider, screen:images())
end)

-- The player's character waits, anchored, while their town streams in round it: with no ground
-- under it yet it fell through to the place's base block, a few studs down, and stood in a pit.
local holding = true
local function hold(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if root and holding then
		root.Anchored = true
	end
end
local holdConn = player.CharacterAdded:Connect(hold)
if player.Character then
	task.spawn(hold, player.Character)
end

local started = os.clock()
local scriptAt = started -- (started moves on after the town step; this doesn't)
-- How long each step took (seconds), shown to the game's owner once it lifts, with the server's
-- own times (the player's LoadInfo attribute), so a slow load can be traced to its step.
local steps: { string } = {}
local stepSecs: { [string]: number } = {} -- by the name's first word
local stepAt = os.clock()
local function stepDone(name: string)
	table.insert(steps, string.format("%s %.1fs", name, os.clock() - stepAt))
	local key = string.match(name, "^%a+") or name
	stepSecs[key] = (stepSecs[key] or 0) + os.clock() - stepAt
	stepAt = os.clock()
end
-- The bar eases on towards creepTo within each step, so it never sits still while one takes its
-- time (it stood at 5% for five seconds and more on a new server); each step's own progress moves
-- it on as before.
local creepTo = 0.2
local spin = RunService.RenderStepped:Connect(function(dt)
	local at = screen.progress
	if at < creepTo then
		screen:set(screen.text, at + (creepTo - at) * (1 - math.exp(-0.25 * dt)))
	end
	screen:step(dt)
end)

local function timeLeft(): number
	return MAX - (os.clock() - started)
end

-- Waits until check() is true (polling, as the attributes it reads come from the server).
local function waitFor(check: () -> boolean)
	while not check() and timeLeft() > 0 do
		task.wait(0.1)
	end
end

-- The town's parts are asked for as soon as it stands, while the rest of the place is still coming
-- in: step 4 used to be the first to ask.
task.spawn(function()
	while player:GetAttribute("TownReady") ~= true do
		if player:GetAttribute("NeedsPlot") == true or timeLeft() <= 0 then
			return
		end
		task.wait(0.05)
	end
	local towns = workspace:WaitForChild("Towns", 10)
	local from = os.clock()
	while towns and os.clock() - from < 10 do
		for _, f in towns:GetChildren() do
			local origin = f:GetAttribute("Origin")
			if f:GetAttribute("Owner") == player.UserId and typeof(origin) == "Vector3" then
				pcall(player.RequestStreamAroundAsync, player, origin, 10)
				return
			end
		end
		task.wait(0.05)
	end
end)

-- 1. The place.
screen:set(LABEL, 0.02)
if not game:IsLoaded() then
	game.Loaded:Wait()
end

stepDone("place")
-- 2. The 3D shapes, which the server loads once when it starts.
creepTo = 0.42
screen:set(LABEL, 0.05)
waitFor(function()
	local total = workspace:GetAttribute("ShapesTotal") :: number?
	local done = workspace:GetAttribute("ShapesLoaded") :: number?
	if total and done and total > 0 then
		screen:set(LABEL, 0.05 + 0.4 * done / total)
	end
	-- (A new player waits for them too: the plot picker flies over the 3D world, and without its
	-- shapes it was bare flat plates.)
	return workspace:GetAttribute("ShapesPlayable") == true or workspace:GetAttribute("ShapesReady") == true
end)

stepDone("shapes")
-- 3. The player's town. No time limit here: lifting the cover before the server has loaded their
-- save would drop them into an empty town. (The server only sets TownReady once it's loaded.)
creepTo = 0.5
screen:set(LABEL, 0.45)
local waited = os.clock()
while player:GetAttribute("NeedsPlot") ~= true and player:GetAttribute("TownReady") ~= true do
	if os.clock() - waited > 20 then
		screen:set("Still loading your town…", 0.45)
	end
	task.wait(0.1)
end
local picking = player:GetAttribute("TownReady") ~= true
stepDone(if picking then "save" else "town")
-- The steps after it get their own time from here.
started = math.max(started, os.clock() - MAX / 2)

local function myTown(): Instance?
	local towns = workspace:FindFirstChild("Towns")
	if towns then
		for _, f in towns:GetChildren() do
			if f:GetAttribute("Owner") == player.UserId then
				return f
			end
		end
	end
	return nil
end
waitFor(function()
	return picking or myTown() ~= nil
end)

stepDone("drawn")
-- Parts arriving from here on (streamed in, or built by the client's modules), so the cover can
-- wait for the ones the camera will see (step 6).
local SETTLE_WINDOW = 0.6 -- seconds of quiet in view before the cover lifts
local SETTLE_PARTS = 25 -- parts in view arriving within that window that still count as quiet
local SETTLE_MAX = 5 -- seconds step 6 may add at most
local SETTLE_QUEUE = 100 -- downloads still waiting that count as done enough
local VIEW_FAR = 1200 -- studs: further than this isn't "in view" (fog, far copies)
local recent: { { t: number, p: BasePart } } = {}
local function inView(p: BasePart): boolean
	local cam = workspace.CurrentCamera
	if not cam or not p.Parent or p.Transparency >= 1 then
		return false
	end
	local pos = p.Position
	if (pos - cam.CFrame.Position).Magnitude > VIEW_FAR then
		return false
	end
	local v, on = cam:WorldToViewportPoint(pos)
	return on and v.Z > 0
end
local addConn = workspace.DescendantAdded:Connect(function(d)
	if d:IsA("BasePart") then
		table.insert(recent, { t = os.clock(), p = d })
	end
end)
-- In-view parts that arrived since `since` (dropping entries older than the window kept).
local function inViewSince(since: number, keep: number): number
	local n = 0
	local kept = {}
	for _, e in recent do
		if e.t >= keep then
			table.insert(kept, e)
		end
		if e.t >= since and inView(e.p) then
			n += 1
		end
	end
	recent = kept
	return n
end
-- Arrived isn't drawn. Roblox's automatic graphics level falls while a join's frames are long, and
-- the lowest ones draw only 500 or 800 studs out, short of a town seen from above: with every part
-- and mesh in, the cover lifted on bare ground, and the town came a few seconds later as the level
-- climbed back, about one step every 2.5 s of even frames (Studio 2026-12-26). The level can't be
-- read, but the triangles drawn show it. drawn() is true once the town's near half is drawn and
-- its far half too: the triangles have jumped, or frames have been even for long enough that the
-- level has nothing left to climb for this view.
local DRAWN_STEP = 3.6 -- seconds of even frames that bring the far half
local DRAWN_LONG = 0.05 -- a frame longer than this, and than twice the usual, starts that again
local DRAWN_JUMP = 1.6 -- the triangles growing this much within half a second: the far half's in
local DRAWN_MAX = 7 -- seconds step 6 may wait for it: a weak device may stay at a low level
local WORLD_WAIT = 2.5 -- seconds into step 6 the rest of the world waits for the town to be drawn
local WORLD_MIN = 1.5 -- seconds it has to build before the cover can lift
local DRAWN_PART = 6 -- triangles for each of the town's parts in view that say it's drawn at all
local drawnFrom: number? = nil -- since when the near half has been drawn
local fullAt: number? = nil -- the triangles once the far half came
local seenTris: { { t: number, n: number } } = {}
local longAt = os.clock()
local usual = 1 / 60
local frameConn = RunService.Heartbeat:Connect(function(dt: number)
	if dt > DRAWN_LONG and dt > usual * 2 then
		longAt = os.clock()
	end
	usual += (math.min(dt, 0.2) - usual) * 0.05
end)
local townParts, townPartsAt = 0, 0
local function drawn(): boolean
	local ok, tris = pcall(function(): number
		return game:GetService("Stats").SceneTriangleCount
	end)
	if not ok or type(tris) ~= "number" then
		tris = math.huge
	end
	-- (A level the player picked themselves doesn't move: the town's drawn as soon as it's here.)
	local okQ, picked = pcall(function(): boolean
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel ~= Enum.SavedQualitySetting.Automatic
	end)
	local now = os.clock()
	if now - townPartsAt > 1 then
		townPartsAt = now
		townParts = 0
		local f = myTown()
		if f then
			for _, d in f:GetDescendants() do
				if d:IsA("BasePart") and d.LocalTransparencyModifier < 1 and inView(d) then
					townParts += 1
				end
			end
		end
	end
	if townParts == 0 or tris < townParts * DRAWN_PART then
		drawnFrom, fullAt = nil, nil
		table.clear(seenTris)
		return false
	end
	local from = drawnFrom or now
	drawnFrom = from
	while seenTris[1] and now - seenTris[1].t > 0.5 do
		table.remove(seenTris, 1)
	end
	-- (Not in its first moments, while the near half itself is still coming in.)
	if now - from > 0.7 and seenTris[1] and tris >= seenTris[1].n * DRAWN_JUMP then
		fullAt = tris
	elseif fullAt and tris < fullAt * 0.7 then
		fullAt = nil -- (The level fell again.)
	end
	table.insert(seenTris, { t = now, n = tris })
	if (okQ and picked) or tris == math.huge then
		return now - from > 0.5
	end
	return fullAt ~= nil or now - math.max(from, longAt) >= DRAWN_STEP
end
-- (Watched from here, behind the downloads, so a town drawn early costs no wait at the end.)
local watching = true
local worldAt: number? = nil -- when the rest of the world was told to build
local function buildWorld()
	if not worldAt then
		worldAt = os.clock()
		print(string.format("[Cartopia] Town drawn at %.1fs (%d parts in view, %s)", os.clock() - scriptAt, townParts, if fullAt then `{fullAt} triangles` elseif drawnFrom then "steady" else "gave up waiting"))
		workspace:SetAttribute("TownDrawn", true)
	end
end
task.spawn(function()
	while watching do
		if drawn() then
			buildWorld()
		end
		task.wait(0.2)
	end
end)
-- 4. Its parts streamed in round its middle, and the countryside round it.
creepTo = 0.58
screen:set(LABEL, 0.5)
local town = myTown()
-- (Picking: round the plot the picker opens on, once it has picked one, else the hub.)
if picking then
	local peekWait = os.clock()
	waitFor(function()
		return player:GetAttribute("PeekAt") ~= nil or os.clock() - peekWait > 6
	end)
end
local peek = player:GetAttribute("PeekAt")
local origin = if town then town:GetAttribute("Origin") :: Vector3? elseif picking then (if typeof(peek) == "Vector3" then peek else Vector3.zero) else nil
if origin and workspace.StreamingEnabled then
	pcall(player.RequestStreamAroundAsync, player, origin, math.max(1, math.min(10, timeLeft())))
end
local streamS = os.clock() - stepAt
screen:set(LABEL, 0.55)
waitFor(function()
	local c = workspace:FindFirstChild("Countryside")
	return picking or (c ~= nil and c:GetAttribute("Drawn") == true)
end)

-- (Split for the owner's line: the stream request, then the countryside drawn round the town.)
stepDone(string.format("streamed (%.1fs + land %.1fs)", streamS, os.clock() - stepAt - streamS))
-- 5. Every mesh, texture and picture in them, downloaded together.
-- One instance for each new mesh, texture or picture under root. Instances, not id strings:
-- PreloadAsync takes a bare id string for a picture, so every mesh id handed over as a string
-- failed ("Asset type does not match requested type", ~110 warnings on join, Studio check
-- 2026-12-25) and the town's meshes weren't fetched here at all.
local function contentOf(root: Instance?, seen: { [string]: boolean }, into: { Instance }): number
	if not root then
		return 0
	end
	local n = 0
	for _, d in root:GetDescendants() do
		local ids: { string } = {}
		if d:IsA("MeshPart") then
			ids = { d.MeshId, d.TextureID }
		elseif d:IsA("Decal") then -- Textures too
			ids = { d.Texture }
		elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then
			ids = { d.Image }
		elseif d:IsA("SpecialMesh") then
			ids = { d.MeshId, d.TextureId }
		end
		local new = false
		for _, id in ids do
			if id ~= "" and not seen[id] then
				seen[id] = true
				n += 1
				new = true
			end
		end
		if new then
			table.insert(into, d)
		end
	end
	return n
end
local seenIds: { [string]: boolean } = {}
local list: { Instance } = {}
local idCount = contentOf(myTown(), seenIds, list) + contentOf(workspace:FindFirstChild("Countryside"), seenIds, list) + contentOf(playerGui, seenIds, list)
local total, done = #list, 0
creepTo = 0.95
screen:set(LABEL, 0.6)
if total > 0 then
	-- In a few batches at once, so one slow download doesn't hold up the rest.
	local BATCHES = 8
	local running = 0
	for b = 1, BATCHES do
		local batch = {}
		for i = b, total, BATCHES do
			table.insert(batch, list[i])
		end
		if #batch > 0 then
			running += 1
			task.spawn(function()
				-- (Called once per id fetched, a mesh's and its texture's each.)
				pcall(ContentProvider.PreloadAsync, ContentProvider, batch, function()
					done = math.min(done + 1, idCount)
					screen:set(LABEL, 0.6 + 0.38 * done / math.max(1, idCount))
				end)
				running -= 1
			end)
		end
	end
	local until_ = os.clock() + PRELOAD
	waitFor(function()
		return running == 0 or os.clock() > until_
	end)
end

stepDone("downloads")
-- 6. What the camera sees stops filling in: the town's streamed parts and what the client's
-- modules build round it (traffic, props, trees). Only in view, and only briefly: the rest of the
-- world keeps coming in out of sight. Any new area is covered without a step of its own.
local settleAt = os.clock()
waitFor(function()
	local now = os.clock()
	-- (A device that isn't getting the whole town drawn, or a new player looking over the plots:
	-- the world's built all the same.)
	if picking or now - settleAt > WORLD_WAIT then
		buildWorld()
	end
	if now - settleAt > SETTLE_MAX then
		return picking or drawn() or now - settleAt > DRAWN_MAX
	end
	-- (And the downloads mostly done: a join with thousands still queued showed a burst of parts
	-- and blank meshes filling in just after the lift, Studio 2026-12-26.)
	-- (And everything's started that waits for the town, and has had a moment to build.)
	return now - settleAt >= SETTLE_WINDOW
		and worldAt ~= nil
		and now - worldAt >= WORLD_MIN
		and workspace:GetAttribute("WorldStarted") == true
		and ContentProvider.RequestQueueSize <= SETTLE_QUEUE
		and inViewSince(now - SETTLE_WINDOW, now - SETTLE_WINDOW) <= SETTLE_PARTS
		and (picking or drawn())
end)
buildWorld()
watching = false
frameConn:Disconnect()
addConn:Disconnect()
recent = {}
stepDone("view")
-- A couple of frames so the first drawn frame has everything, then the car drives off.
for _ = 1, 3 do
	RunService.RenderStepped:Wait()
end
if timeLeft() <= 0 then
	warn("[Cartopia] Still loading after " .. MAX .. " seconds; showing the game anyway.")
end
-- Let the character go, standing on whatever is under it now.
holding = false
holdConn:Disconnect()
do
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and root then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		local hit = workspace:Raycast(root.Position + Vector3.new(0, 4, 0), Vector3.new(0, -100, 0), params)
		if hit and humanoid then
			local up = humanoid.HipHeight + root.Size.Y / 2 + 0.1
			character:PivotTo(CFrame.new(hit.Position + Vector3.new(0, up, 0)) * root.CFrame.Rotation)
		end
		root.Anchored = false
	end
end
screen:finish()
-- (Pop-ups that open by themselves wait for this: client/Picking.)
player:SetAttribute("CoverLifted", true)
-- This join's timings, by device and nothing else, for server/JoinStats (real phones' numbers):
-- sent once the client's own modules have started (their total is one of them), or after 30 s.
task.spawn(function()
	local total = os.clock() - scriptAt
	local waitFrom = os.clock()
	while player:GetAttribute("StartInfo") == nil and os.clock() - waitFrom < 30 do
		task.wait(0.5)
	end
	local info = player:GetAttribute("StartInfo")
	local startS = type(info) == "string" and tonumber(string.match(info, "start ([%d%.]+)s")) or nil
	local UserInputService = game:GetService("UserInputService")
	local device = "pc"
	local okTv, tv = pcall(function()
		return game:GetService("GuiService"):IsTenFootInterface()
	end)
	if okTv and tv then
		device = "console"
	elseif UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		local cam = workspace.CurrentCamera
		local v = if cam then cam.ViewportSize else Vector2.new(1280, 800)
		device = if math.min(v.X, v.Y) < 700 then "phone" else "tablet"
	end
	local remotes = game:GetService("ReplicatedStorage"):WaitForChild("Cartopia", 30)
	local event = remotes and remotes:WaitForChild("JoinStats", 30)
	if event and event:IsA("RemoteEvent") then
		event:FireServer({
			device = device,
			total = total,
			place = stepSecs.place,
			town = (stepSecs.shapes or 0) + (stepSecs.town or stepSecs.save or 0) + (stepSecs.drawn or 0),
			stream = stepSecs.streamed,
			download = (stepSecs.downloads or 0) + (stepSecs.view or 0),
			start = startS,
		})
	end
end)
spin:Disconnect()
-- The owner (Kegan) sees where the time went, for half a minute in the corner.
local OWNER = 122354997
local countryside = workspace:FindFirstChild("Countryside")
local drawInfo = countryside and countryside:GetAttribute("DrawInfo")
local line = string.format("Load %.0fs: %s", os.clock() - started, table.concat(steps, " · ")) .. (if type(drawInfo) == "string" then " (land " .. drawInfo .. ")" else "")
local server = player:GetAttribute("LoadInfo")
local shapes = workspace:GetAttribute("ShapesSeconds")
local full = line .. "\nServer: " .. (if type(server) == "string" then server else "?") .. (if type(shapes) == "number" then string.format(" · shapes ready %.0fs after start", shapes) else "")
print("[Cartopia] " .. full)
if player.UserId == OWNER then
	-- A few big numbers for a minute, readable on a phone at a glance: the whole wait since the
	-- game's first script ran, then its biggest parts. (The full lines are in the output log.)
	local gui = Instance.new("ScreenGui")
	gui.Name = "LoadTimes"
	gui.DisplayOrder = 50
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -16)
	card.Size = UDim2.new(0.92, 0, 0.2, 0)
	card.BackgroundColor3 = Color3.new(0, 0, 0)
	card.BackgroundTransparency = 0.3
	card.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = card
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.Parent = card
	local total = os.clock() - scriptAt
	local cells: { any } = {
		{ "JOIN", total },
		{ "PLACE", stepSecs.place },
		{ "TOWN", (stepSecs.shapes or 0) + (stepSecs.town or stepSecs.save or 0) + (stepSecs.drawn or 0) },
		{ "STREAM", stepSecs.streamed },
		{ "DOWNLOAD", (stepSecs.downloads or 0) + (stepSecs.view or 0) },
		{ "START", nil },
	}
	local startValue: TextLabel? = nil
	for _, c in cells do
		local cell = Instance.new("Frame")
		cell.BackgroundTransparency = 1
		cell.Size = UDim2.new(1 / #cells, 0, 0.9, 0)
		cell.Parent = card
		local value = Instance.new("TextLabel")
		value.BackgroundTransparency = 1
		value.Size = UDim2.new(1, 0, 0.66, 0)
		value.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
		value.TextScaled = true
		value.TextColor3 = if c[1] == "JOIN" then Color3.fromRGB(255, 214, 80) else Color3.new(1, 1, 1)
		value.Text = if c[2] then string.format("%.1f", c[2] :: number) else "…"
		value.Parent = cell
		local name = Instance.new("TextLabel")
		name.BackgroundTransparency = 1
		name.Position = UDim2.new(0, 0, 0.66, 0)
		name.Size = UDim2.new(1, 0, 0.3, 0)
		name.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
		name.TextScaled = true
		name.TextColor3 = Color3.fromRGB(200, 200, 200)
		name.Text = c[1]
		name.Parent = cell
		if c[1] == "START" then
			startValue = value
		end
	end
	-- The client's own modules' start total, once it's in (often after the lift).
	local function showStart()
		local info = player:GetAttribute("StartInfo")
		local secs = type(info) == "string" and tonumber(string.match(info, "start ([%d%.]+)s"))
		if secs and startValue then
			startValue.Text = string.format("%.1f", secs)
		end
	end
	showStart()
	local conn = player:GetAttributeChangedSignal("StartInfo"):Connect(showStart)
	gui.Parent = playerGui
	task.delay(60, function()
		conn:Disconnect()
		gui:Destroy()
	end)
end
