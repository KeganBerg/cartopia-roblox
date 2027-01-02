--!strict
-- Warp pads (server/World.warpPad): one at the front of every town. Step or drive onto one, tap it,
-- or tap the HUD's 🌀 WARP button, and a picker asks "Where to?": your own town, your town square
-- or the hub plaza on foot (Roblox's own walking), a surprise, the
-- towns of everyone in this server, then your Roblox friends' towns wherever they are (offline or
-- on another server they show as last saved, server/AwayTowns). Picking one warps you there: the
-- screen swirls into spinning rainbow colour, you land at their town's gate, and it clears again.
--
-- Its Places section (shared/Places) shows the world map, turned so Velora City is on the right,
-- with a pin on each place out past the towns and a dot where you are: tap a pin or its Go! row and
-- you're driving in on the road there. Secrets get no pin, only a rumour or two to go on.
-- Friends in this server show on it as their headshot: tap one to warp to them (server op "friend").
--
-- This also brings the pads to life near you: the light runs in along each one's four chevrons, and
-- its floating label steps aside for the gate's own board.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Parent.Ui)
local Compass = require(script.Parent.Parent.Compass)
local Remote = require(script.Parent.Parent.Remote)
local TownCamera = require(script.Parent.Parent.TownCamera)
local Picking = require(script.Parent.Parent.Picking)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local ClueCard = require(script.Parent.ClueCard)
local PicTile = require(script.Parent.Parent.PicTile)
local FoundList = require(script.Parent.FoundList)
local MapFind = require(script.Parent.MapFind) :: any
local RaceLock = require(script.Parent.Parent.RaceLock) :: any
local CityGps = require(script.Parent.Parent.CityGps) :: any
local GuideMe = require(script.Parent.Parent.GuideMe)
local GuidePill = require(script.Parent.Parent.GuidePill)

local Warp = {}
-- Opens the "Where to?" picker (set by start).
Warp.open = function() end
Warp.map = function() end
-- (Set once they've warped anywhere: the "warp" tip goes, client/Popups/Tips.)
Warp.used = false
-- Warps straight somewhere ("hub", "place:<id>", ...; see travel below) with the swirl, as a Warp
-- menu row does (set by start; Goals' Go uses it). false: not ready yet.
Warp.go = function(_to: string, _name: string?): boolean
	return false
end

local RADIUS = 16 -- how close to a pad's middle counts as on it (its disc is 18 across)
-- How far from a pad's middle to step before it can open again: just off its disc (it was 26, a
-- good few steps past the rim, so walking off and back on did nothing; Kegan, 2026-12-11).
local LEAVE = RADIUS + 3
local ANIMATE = 700 -- pads further than this from the camera keep still
local LABEL_FROM = 150 -- a pad's floating label shows from this far off (nearer, its gate says it)
local ROW_H = 80
local MAX_FRIENDS = 30
local MAP_ASPECT = 1.25 -- the world map card's width over its height
-- The big world map (M): how far in it zooms, the places named at any zoom, how near you another
-- place is named too, the zoom from which every place is named, and how close (on the card, in
-- the HUD's units) Side Quest ❗ stand to share one badge.
local MAP_MAX_ZOOM = 3.2
local MAP_MAJOR: { [string]: boolean } = { hub = true, meridian = true, highvale = true, find = true }
local MAP_NEAR = 2400
local MAP_NAMES_ZOOM = 1.9
local MAP_CLUSTER = 80
-- Zoomed out the map keeps to one clear marker an area (Kegan, 2026-12-28: "To busy.."): a pin this
-- close to a bigger one waits until you zoom in (MAP_NAMES_ZOOM), a quest or clue this close to a pin
-- rides on it as one small tag (tap it: zoomed in until they part), a clue's circle too small on
-- screen to search in is just its 🔍, and a sight's small disc only shows with this much room round it.
local MAP_PIN_GAP = 74
local MAP_FOLD = 54
local MAP_RING_MIN = 60
local MAP_ROOM = 12
local MAP_EASE = 0.28 -- seconds a zoom takes to settle
local FARM_DISC = 24 -- the farms' discs on the world map (shared/Places.FARMS)
local FARM_NAME = 15 -- their names' text size
local FARM_NEAR = 900 -- studs: farms this close to you are named at any zoom
local MAP_PANEL_W, MAP_PANEL_H = 1100, 780

-- The world map's picture (Shared.WorldMapArt, tools/worldmap), or nil until it's uploaded.
local function worldMapArt(): { id: number }?
	local ok, art = pcall(function()
		local m = ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("WorldMapArt")
		return if m then require(m) :: any else nil
	end)
	return if ok and type(art) == "table" and type(art.id) == "number" and art.id ~= 0 then art else nil
end

local Places: any = nil
local function places(): any
	if not Places then
		local ok, m = pcall(function()
			return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))
		end)
		Places = if ok then m else false
	end
	return Places or nil
end

-- Whether this player has found a city (Velora City, Downtown Highvale, its districts) by road, or
-- been inside a secret (the sewer, the Rooftop Run, the Skyframe...): the server keeps the list
-- (server/Prefs) in the FoundPlaces attribute and refuses a warp to anything findable that isn't on
-- it, so every id in shared/Places.FINDABLE is checked here. Other places are always open.
local function found(id: string): boolean
	-- (Velora Arena, Sal's Cabs Velora Parcel Co. and The Hideout open with Velora.)
	if id == "arena" or id == "taxi" or id == "parcel" or id == "hideout" or id == "crewrow" then
		id = "meridian"
	elseif id == "seaportfish" then
		id = "seaport"
	end
	local P = places()
	if not (P and P.FINDABLE and P.FINDABLE[id]) then
		return true
	end
	local raw = game:GetService("Players").LocalPlayer:GetAttribute("FoundPlaces")
	if type(raw) ~= "string" then
		return false
	end
	local ok, list = pcall(function()
		return game:GetService("HttpService"):JSONDecode(raw)
	end)
	return ok and type(list) == "table" and table.find(list, id) ~= nil
end
Warp.found = found

-- What the maps say about their quests and clues, and the lands past the edges with a map each.
local function hintsOf(): any
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapHints"))
end
local function regionsOf(): any
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapRegions"))
end

-- The Breakaway's last sighting (shared/MapHints.wild).
function Warp.wild(): any
	local info = ReplicatedStorage:FindFirstChild("Breakaway")
	if not info then
		return nil
	end
	local me = Players.LocalPlayer
	return hintsOf().wild(function(name: string): any
		return info:GetAttribute(name)
	end, function(name: string): any
		return me:GetAttribute(name)
	end, workspace:GetServerTimeNow(), math.floor(DateTime.now().UnixTimestampMillis / 86400000))
end

-- Every quest, story mission and clue this player has, on whichever map (shared/MapHints), and
-- tonight's street meet and the storm while they're on.
local function mapHints(): { any }
	local out: { any } = {}
	local me = Players.LocalPlayer
	pcall(function()
		local Hints = hintsOf()
		local Quests = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SideQuests")) :: any
		local progress = Quests.decode(me:GetAttribute("SideQuests") :: string?)
		out = Hints.quests(progress)
		for _, h in Hints.clues(progress, function(name: string): any
			return me:GetAttribute(name)
		end) do
			table.insert(out, h)
		end
	end)
	-- The Citywide Mystery (shared/LineZero), once they've read the case board.
	pcall(function()
		local raw = me:GetAttribute("LineZero")
		if type(raw) == "string" then
			local shift = workspace:GetAttribute("LineZeroShift")
			local now = workspace:GetServerTimeNow() + (if type(shift) == "number" then shift else 0)
			local h = hintsOf().mystery(game:GetService("HttpService"):JSONDecode(raw), now)
			if h then
				table.insert(out, h)
			end
		end
	end)
	-- The Breakaway (shared/Breakaway): where it was last seen, for everyone, always.
	pcall(function()
		local h = Warp.wild()
		if h then
			table.insert(out, h)
		end
	end)
	-- After Dark (shared/AfterDark): a 🌙 at tonight's street meet, only while it's on.
	pcall(function()
		local on, spot = (require(script.Parent.Parent.AfterDark) :: any).state()
		if on and spot then
			table.insert(out, { id = "afterdark", icon = "🌙", name = "After Dark", text = `Tonight's street meet: {spot.name}.`, x = spot.x, z = spot.z, region = regionsOf().at(spot.x, spot.z).id })
		end
	end)
	-- The storm (shared/Storms): a 🌪️ where the funnel is (or will touch down), only while it's on.
	pcall(function()
		local Storms = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Storms")) :: any
		local st = Storms.at(workspace:GetServerTimeNow())
		if st.phase ~= "calm" then
			table.insert(out, { id = "storm", icon = "🌪️", name = `{st.storm.rating.name} tornado`, text = if st.phase == "form" then "Touching down here!" else "On the ground right here!", x = st.x, z = st.z, region = regionsOf().at(st.x, st.z).id })
		end
	end)
	return out
end
Warp.hints = mapHints

-- Which map (shared/MapRegions) you're on, "main" when there's nowhere to go by.
local function regionHere(): string
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local ok, r = pcall(function()
			return regionsOf().at(root.CFrame.Position.X, root.CFrame.Position.Z)
		end)
		if ok and r then
			return r.id
		end
	end
	return "main"
end

-- ---- The world map ---------------------------------------------------------------------------------
-- Turned so Velora is on the right (shared/Places.mapXY): the towns' rings and the countryside on
-- the left, the farmland round them, Downtown Highvale at the farmland's corner and the highway on
-- out to Velora City.
local MAP_EXT_X = 23400 -- studs across the card (Velora and its outskirts whole at the right)
local MAP_EXT_Y = MAP_EXT_X / MAP_ASPECT -- studs down it (the same scale both ways)
local MAP_CX = 2550 -- the "across" value at the card's middle (the card's middle "up" is 0)

local function mapPos(P: any, x: number, z: number): UDim2
	local across, up = P.mapXY(x, z)
	return UDim2.fromScale(0.5 + (across - MAP_CX) / MAP_EXT_X, 0.5 - up / MAP_EXT_Y)
end

-- A world-square (sides along x and z) drawn on the turned map: centre (x, z), sides w (x) by d (z).
local function worldRect(P: any, parent: Instance, name: string, x: number, z: number, w: number, d: number, color: string?, round: number?): Frame
	local f = Ui.new("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = mapPos(P, x, z),
		Size = UDim2.fromScale(w / MAP_EXT_X, d / MAP_EXT_Y),
		Rotation = -45, -- world x runs up-right / down-left on the map
		BackgroundColor3 = if color then Color3.fromHex(color) else Color3.new(1, 1, 1),
		BackgroundTransparency = if color then 0 else 1,
		BorderSizePixel = 0,
		Parent = parent,
	})
	if round then
		Ui.new("UICorner", { CornerRadius = UDim.new(round, 0), Parent = f })
	end
	return f
end

-- A road from (x0, z0) to (x1, z1), `px` wide.
local function mapLine(P: any, parent: Instance, x0: number, z0: number, x1: number, z1: number, px: number, color: string, transparency: number?)
	local a0, u0 = P.mapXY(x0, z0)
	local a1, u1 = P.mapXY(x1, z1)
	local len = math.sqrt((a1 - a0) ^ 2 + (u1 - u0) ^ 2)
	local f = Ui.new("Frame", {
		Name = "Road",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5 + ((a0 + a1) / 2 - MAP_CX) / MAP_EXT_X, 0.5 - (u0 + u1) / 2 / MAP_EXT_Y),
		Size = UDim2.new(len / MAP_EXT_X, 0, 0, px),
		Rotation = -math.deg(math.atan2(u1 - u0, a1 - a0)),
		BackgroundColor3 = Color3.fromHex(color),
		BackgroundTransparency = transparency or 0,
		BorderSizePixel = 0,
		Parent = parent,
	})
	Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = f })
end

type Pad = { model: Model, at: Vector3, arrows: { BasePart }, sign: BillboardGui? }

-- The pads in the world, keeping the entries in `have` and adding any that have arrived since.
local function pads(have: { Pad }?): { Pad }
	local out: { Pad } = {}
	local known: { [Instance]: boolean } = {}
	for _, p in have or {} do
		if p.model.Parent then
			table.insert(out, p)
			known[p.model] = true
		end
	end
	local world = workspace:FindFirstChild("World")
	local folder = world and world:FindFirstChild("Warps")
	if not folder then
		return out
	end
	for _, m in folder:GetChildren() do
		if m:IsA("Model") and m.PrimaryPart and not known[m] then
			local top = m:FindFirstChild("Top")
			local pad: Pad = { model = m, at = m.PrimaryPart.Position, arrows = {}, sign = (top and top:FindFirstChildOfClass("BillboardGui")) :: BillboardGui? }
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") and string.sub(p.Name, 1, 5) == "Arrow" then
					table.insert(pad.arrows, p)
				end
			end
			table.insert(out, pad)
		end
	end
	return out
end

-- Roblox friends who aren't in this server: { id, name, cartopia, online }, Cartopia players first.
local function friendsAway(): { any }
	local me = Players.LocalPlayer
	local out: { any } = {}
	local seen: { [number]: boolean } = {}
	local ok, online = pcall(me.GetFriendsOnline, me, 200)
	if ok and type(online) == "table" then
		for _, f in online do
			if not Players:GetPlayerByUserId(f.VisitorId) then
				seen[f.VisitorId] = true
				table.insert(out, { id = f.VisitorId, name = f.DisplayName or f.UserName, online = true, cartopia = f.PlaceId == game.PlaceId })
			end
		end
	end
	local pagesOk, pages = pcall(Players.GetFriendsAsync, Players, me.UserId)
	if pagesOk and pages then
		for _, f in (pages :: FriendPages):GetCurrentPage() do
			-- (Banned or deleted accounts come back named "Account Deleted": nobody to visit.)
			local deleted = f.Username == "Account Deleted" or f.DisplayName == "Account Deleted" or (f :: any).IsBanned == true
			if not seen[f.Id] and not deleted and not Players:GetPlayerByUserId(f.Id) then
				table.insert(out, { id = f.Id, name = f.DisplayName or f.Username, online = false, cartopia = false })
			end
		end
	end
	table.sort(out, function(a, b)
		local ra = if a.cartopia then 0 elseif a.online then 1 else 2
		local rb = if b.cartopia then 0 elseif b.online then 1 else 2
		if ra ~= rb then
			return ra < rb
		end
		return a.name < b.name
	end)
	return out
end

function Warp.start(ctx: any)
	local me = Players.LocalPlayer
	-- The world's pads arrive as it streams in (some may come after this starts): looked for again
	-- every couple of seconds while any are missing.
	local all = pads()
	local lastLook = os.clock()
	local function lookAgain(t: number)
		if t - lastLook < 2 then
			return
		end
		lastLook = t
		local world = workspace:FindFirstChild("World")
		local folder = world and world:FindFirstChild("Warps")
		if folder and #folder:GetChildren() ~= #all then
			all = pads(all)
		end
	end
	local open: Instance? = nil
	local busy = false
	local quietUntil = 0
	local onPad: Model? = nil

	-- The swirl: the screen fills with spinning rainbow colour round a big 🌀, then clears on
	-- wherever you've landed.
	local swirlGui: ScreenGui? = nil
	local function swirl(closing: boolean)
		if not swirlGui then
			local gui = Ui.new("ScreenGui", { Name = "WarpSwirl", IgnoreGuiInset = true, DisplayOrder = 60, ResetOnSpawn = false, Parent = me:WaitForChild("PlayerGui") })
			local fill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Parent = gui })
			local g = Instance.new("UIGradient")
			g.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHex("#40c4ff")),
				ColorSequenceKeypoint.new(0.35, Color3.fromHex("#b388ff")),
				ColorSequenceKeypoint.new(0.7, Color3.fromHex("#ff80ab")),
				ColorSequenceKeypoint.new(1, Color3.fromHex("#ffe57f")),
			})
			g.Parent = fill
			local icon = Ui.text({ Name = "Icon", Text = "🌀", TextSize = 120, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 0), TextTransparency = 1, Parent = gui })
			swirlGui = gui
			task.spawn(function()
				local t0 = os.clock()
				while gui.Parent do
					local t = os.clock() - t0
					g.Rotation = (t * 220) % 360
					icon.Rotation = -t * 540
					task.wait()
				end
			end)
		end
		local gui = swirlGui :: ScreenGui
		local fill = gui:FindFirstChild("Fill") :: Frame
		local icon = gui:FindFirstChild("Icon") :: TextLabel
		local info = TweenInfo.new(if closing then 0.4 else 0.5, Enum.EasingStyle.Quad, if closing then Enum.EasingDirection.In else Enum.EasingDirection.Out)
		local tween = TweenService:Create(fill, info, { BackgroundTransparency = if closing then 0 else 1 })
		TweenService:Create(icon, info, { TextTransparency = if closing then 0 else 1, Size = if closing then UDim2.fromOffset(240, 240) else UDim2.fromOffset(600, 600) }):Play()
		tween:Play()
		local cam = workspace.CurrentCamera
		if cam then
			local fov = cam.FieldOfView
			TweenService:Create(cam, TweenInfo.new(0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 0, true), { FieldOfView = math.min(fov + 15, 110) }):Play()
		end
		tween.Completed:Wait()
		if not closing then
			gui:Destroy()
			swirlGui = nil
		end
	end

	-- A warp that leaves you in your car (a secret road, the Raceway's pit lane): if you were already
	-- driving, the car kept the way it faced before. Once it's arrived by one of spots ({ x, z, dx,
	-- dz } in the world), it's turned that way, camera behind (client/CarDrive.place).
	local function faceOnArrival(spots: { any })
		task.spawn(function()
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			for _ = 1, 60 do
				local p = root.Position
				for _, sp in spots do
					if (p.X - sp.x) ^ 2 + (p.Z - sp.z) ^ 2 < 400 then
						require(script.Parent.Parent:WaitForChild("CarDrive")).place(CFrame.lookAt(p, p + Vector3.new(sp.dx, 0, sp.dz)))
						return
					end
				end
				task.wait(0.05)
			end
		end)
	end

	-- Warps to a town: a player's id, or "home".
	local function travel(to: number | string, name: string?)
		if open then
			open:Destroy()
			open = nil
		end
		pcall(Sfx.jet)
		if name then
			ctx.toast(`🌀 Warping to {name}…`)
		end
		swirl(true)
		local ok, res
		if to == "square" or to == "hub" then
			-- On foot, with Roblox's own walking camera and controls.
			ok = Remote.social("walk", to)
			if ok then
				ctx.setVisit(nil)
				if TownCamera.isWalking() then
					-- Already walking or driving: just there now (the server took them out of the car).
				else
					TownCamera.setWalking(true, true)
				end
			end
		elseif type(to) == "string" and string.sub(to, 1, 7) == "secret:" then
			-- On foot by a secret's way in, with Roblox's own walking camera and controls (or, for a
			-- secret road, in their car on it: the server says "drive", as for a place).
			ok, res = Remote.social("secret", string.sub(to, 8))
			if ok then
				ctx.setVisit(nil)
				if res ~= "drive" and not TownCamera.isWalking() then
					TownCamera.setWalking(true, true)
				end
				if res == "deep" then
					(require(script.Parent.Parent:WaitForChild("Depths")) :: any).toSeal()
				end
				if res == "drive" then
					-- (Already driving, the car kept the way it faced before the warp: face the way in.)
					local spot = (require(ReplicatedStorage.Shared.Places) :: any).secretSpot(string.sub(to, 8))
					if spot and spot.dx then
						faceOnArrival({ spot })
					end
				end
			end
		elseif to == "raceway" then
			-- Driven there: the server puts them in their car in the raceway's pit lane.
			local cartopia = game:GetService("ReplicatedStorage"):FindFirstChild("Cartopia")
			local r = cartopia and cartopia:FindFirstChild("Raceway")
			ok = r ~= nil and r:IsA("RemoteEvent")
			if ok then
				(r :: RemoteEvent):FireServer("travel")
				ctx.setVisit(nil)
				-- (Facing up the pit lane, camera behind it, not back through the pit wall's fence:
				-- play-test 4, the story's Raceway Duel GO.)
				faceOnArrival((require(ReplicatedStorage.Shared.Raceway) :: any).WORLD_ARRIVE)
			end
		elseif type(to) == "string" and string.sub(to, 1, 6) == "place:" then
			-- Driven in: the server puts them in their car on the road into the place.
			ok = Remote.social("place", string.sub(to, 7))
			if ok then
				ctx.setVisit(nil)
			end
		elseif type(to) == "string" and string.sub(to, 1, 7) == "friend:" then
			-- To a friend in this server (their ping on the world map): in your car behind theirs
			-- when they're driving, else on foot beside them with Roblox's own walking camera.
			ok, res = Remote.social("friend", tonumber(string.sub(to, 8)))
			if ok then
				ctx.setVisit(nil)
				local up = type(res) == "table" and res.up == true
				if (res == "foot" or up) and not TownCamera.isWalking() then
					TownCamera.setWalking(true, true)
				end
				if up then
					-- Up a tower: by lift to their floor or roof (built round you on the way up).
					local at = Vector3.new(res.x, res.y, res.z)
					local Lifts = require(script.Parent.Parent:WaitForChild("Lifts")) :: any
					if not Lifts.joinAt(at) then
						-- (Not on any floor: right beside them.)
						local char = Players.LocalPlayer.Character
						if char then
							char:PivotTo(CFrame.new(at + Vector3.new(0, 1, 0)))
						end
					end
				end
			end
		elseif to == "home" then
			ok = true
			if TownCamera.isWalking() then
				-- (Going back to the town view takes them home: Hud's onWalking.)
				TownCamera.setWalking(false)
			else
				Remote.social("home", nil, true)
			end
			ctx.setVisit(nil)
		else
			ok, res = Remote.social("visit", to)
			if ok and type(res) == "table" then
				ctx.setVisit(res)
			end
		end
		-- Landing at their gate shouldn't open the picker again straight away.
		quietUntil = os.clock() + 3
		task.wait(0.15)
		pcall(Sfx.unlock)
		swirl(false)
	end

	-- Anything going wrong on the way (the server not answering, a camera hiccup) must never leave
	-- the pad and the WARP button stuck busy for the rest of the visit.
	local function go(to: number | string, name: string?)
		if busy then
			return
		end
		busy = true
		-- (The "warp" tip, client/Popups/Tips, goes once you've used it.)
		Warp.used = true
		local ok, err = pcall(travel, to, name)
		if not ok then
			warn(`[Cartopia] warp: {err}`)
			if swirlGui then
				pcall(swirl, false)
			end
			quietUntil = os.clock() + 1
		end
		busy = false
	end
	-- (A squad's leader bringing everyone along: client/Squads.)
	Warp.go = go

	local function row(list: Instance, order: number, o: { name: string, line: string, userId: number?, icon: string?, onGo: () -> (), kind: string?, button: string?, here: boolean? })
		local r = Ui.new("Frame", { Name = o.name, LayoutOrder = order, Size = UDim2.new(1, 0, 0, ROW_H), BackgroundColor3 = Ui.WHITE, Parent = list }, {
			Ui.corner(16),
			Ui.stroke(3, Color3.fromHex("#b39ddb")),
		})
		local pic = Ui.new("Frame", { Position = UDim2.fromOffset(12, (ROW_H - 56) / 2), Size = UDim2.fromOffset(56, 56), BackgroundColor3 = Color3.fromHex("#ede7f6"), Parent = r }, { Ui.round() })
		if o.userId then
			Ui.new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = `rbxthumb://type=AvatarHeadShot&id={o.userId}&w=60&h=60`, Parent = pic }, { Ui.round() })
		else
			Ui.text({ Text = o.icon or "🏠", TextSize = 32, Size = UDim2.fromScale(1, 1), Parent = pic })
		end
		if o.here then
			-- Where you are already: a quiet YOU'RE HERE tag, not the list's brightest GO! (Studio
			-- check 2026-12-25: "You're home already" still had a big green GO!).
			local tag = Ui.new("Frame", { Name = "Here", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, -1), Size = UDim2.fromOffset(112, 40), BackgroundColor3 = Color3.fromHex("#ede7f6"), Parent = r }, {
				Ui.corner(20),
				Ui.stroke(2.5, Color3.fromHex("#b39ddb")),
			})
			Ui.text({ Text = "HERE", TextSize = 20, TextColor3 = Color3.fromHex("#5e35b1"), Size = UDim2.fromScale(1, 1), Parent = tag })
		else
			Ui.buy({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, -1), Size = UDim2.fromOffset(112, 50), Parent = r }, o.button or "Go!", o.kind or "garage", o.onGo, 22)
		end
		-- The words stop 14 short of Go! and shrink to fit that room rather than run under it
		-- (Kegan, 2026-12-14: "Make sure text doesn't overlap buttons").
		local nameL = Ui.text({ Name = "Name", Text = o.name, TextSize = 21, TextScaled = true, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(80, 12), Size = UDim2.new(1, -218, 0, 26), Parent = r })
		Ui.new("UITextSizeConstraint", { MaxTextSize = 21, MinTextSize = 15, Parent = nameL })
		local lineL = Ui.text({ Name = "Line", Text = o.line, Body = true, Weight = "heavy", TextSize = 16, TextScaled = true, TextColor3 = Color3.fromHex("#37506a"), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(80, 42), Size = UDim2.new(1, -218, 0, 20), Parent = r })
		Ui.new("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 13, Parent = lineL })
	end

	local function heading(list: Instance, order: number, text: string)
		Ui.text({ Name = "Heading", Text = text, TextSize = 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 34), Parent = list })
	end

	local placesSection: (Instance, () -> number, any) -> ()
	local worldMapPanel: (focus: { [string]: any }?) -> ()
	-- The world map: the land, the roads, a pin on each place out past the towns (tap one to go)
	-- and a dot where you are, kept up to date while the map is open.
	-- Kegan, 2026-12-18 ("expand the map to not make it as busy"): the big map (M) fills most of
	-- the screen and drags and zooms (mouse wheel, pinch, + and -); only the main places (and any
	-- near you) are named until you zoom in or point at a pin; the Side Quests' ❗ group into one
	-- badge per area (tap it to zoom in there). The Warp menu's small map is the same map, zoomed
	-- out, with a button (and its badges) opening the big one.
	-- opts.big: the big map. opts.size: its size in the HUD's units before Roblox lays it out.
	-- opts.focus: open zoomed in at a spot. opts.region: which land's map (shared/MapRegions; where
	-- you are by default). opts.pick: open with this quest's or clue's card up.
	local function worldMap(list: Instance, order: number, P: any, hintOrder: number?, opts: { [string]: any }?)
		local o: { [string]: any } = opts or {}
		local big = o.big == true
		local mapH = 380
		local Regions = regionsOf()
		local region = Regions.byId[o.region or regionHere()] or Regions.byId.main
		local main = region.id == "main"
		-- (A point of this land's map, 0-1; the plain drawing below is the main one's.)
		local function mapPos(_P: any, x: number, z: number): UDim2
			local px, py = Regions.point(region, x, z)
			return UDim2.fromScale(px, py)
		end
		local maxZoom: number = region.zoom
		-- (Up close already: every place on a land's own map is named.)
		local function allNamed(z: number): boolean
			return not main or z >= MAP_NAMES_ZOOM
		end
		-- (The big map's key and its page count have a row of their own over the map, so they never cover any
		-- of it. Kegan, 2027-01-02: "This menu is still overlapping with the map".)
		local KEY = if big then 36 + 14 else 0 -- (LEGEND_H, and 8 to see between the outlines)
		local under, rest = UDim2.fromOffset(0, KEY), UDim2.new(1, 0, 1, -KEY)
		local card = Ui.new("Frame", { Name = "WorldMap", LayoutOrder = order, Position = under, Size = if big then rest else UDim2.new(1, 0, 0, mapH), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ClipsDescendants = true, Parent = list }, {
			Ui.corner(18),
			Ui.stroke(3, Color3.fromHex("#b39ddb")),
		})
		Ui.new("UIGradient", { Rotation = 90, Color = Ui.seq(region.card[1], region.card[2]), Parent = card })
		local conns: { RBXScriptConnection } = {}
		-- (Taps and drags on the card's plain edges, under the map.)
		local catcher = Ui.new("TextButton", { Name = "Drag", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = card }) :: TextButton
		catcher:SetAttribute("NoMotion", true)
		local area = Ui.new("Frame", { Name = "Area", BackgroundTransparency = 1, Size = UDim2.fromOffset(math.floor(mapH * MAP_ASPECT), mapH), Parent = card })

		-- The view: the card's size in the HUD's units, how far in it's zoomed (1 = the whole map
		-- fits) and which point of the map (0-1 across and down) is in its middle.
		local hudScale = ctx.gui:FindFirstChildOfClass("UIScale") :: UIScale?
		local function scaleNow(): number
			return if hudScale then hudScale.Scale else 1
		end
		local function viewSize(): Vector2
			local abs = card.AbsoluteSize
			if abs.X > 1 and abs.Y > 1 then
				return abs / scaleNow()
			end
			return if o.size then o.size - Vector2.new(0, KEY) else Vector2.new(mapH * MAP_ASPECT + 40, mapH)
		end
		local zoom, fx, fy = 1, 0.5, 0.5
		local AW, AH = mapH * MAP_ASPECT, mapH -- the map's size now (the HUD's units)
		local function frame(): (Vector2, number, number)
			local v = viewSize()
			local baseW = math.min(v.X, v.Y * MAP_ASPECT)
			AW, AH = baseW * zoom, baseW * zoom / MAP_ASPECT
			-- The map never slides off the card: centred while it's smaller, edges held after.
			local hx, hy = v.X / 2 / AW, v.Y / 2 / AH
			fx = if hx >= 0.5 then 0.5 else math.clamp(fx, hx, 1 - hx)
			fy = if hy >= 0.5 then 0.5 else math.clamp(fy, hy, 1 - hy)
			return v, v.X / 2 - fx * AW, v.Y / 2 - fy * AH
		end
		local shade: (left: number, top: number, v: Vector2) -> () = function() end
		-- (Everything on the map sits at a point of it, so a zoom easing in carries it all along; a
		-- drag takes over from one still easing.)
		local easing: Tween? = nil
		local function place(animate: boolean?)
			local v, left, top = frame()
			shade(left, top, v)
			local size, pos = UDim2.fromOffset(AW, AH), UDim2.fromOffset(left, top)
			if easing then
				easing:Cancel()
				easing = nil
			end
			if animate then
				local t = TweenService:Create(area, TweenInfo.new(MAP_EASE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = size, Position = pos })
				easing = t
				t:Play()
			else
				area.Size, area.Position = size, pos
			end
		end
		place()

		-- The land. First a plain drawing of it (cliffs, farmland, roads, Highvale, Velora), always,
		-- so the map is never blank: the picture below is a decal the server has to look up
		-- (server/Splash, Shared.Pictures) and it shows nothing until then (2026-12-18: Kegan's map was
		-- a bare green sheet). Once every piece of the picture has loaded, the drawing is hidden.
		local plainMap = Ui.new("Frame", { Name = "Plain", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = area })
		if not main then
			-- (A land past the edges: its roads, and the island's own shape.)
			local L = P.landscape()
			if region.id == "island" then
				Ui.new("Frame", { Name = "Sand", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.84), BackgroundColor3 = Color3.fromHex("#f5cf7d"), Parent = plainMap }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
				Ui.new("Frame", { Name = "Green", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.7), BackgroundColor3 = Color3.fromHex("#6fb35c"), Parent = plainMap }, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
			end
			for _, road in (if region.id == "desert" then L.DESERT_ROADS elseif region.id == "snow" then L.SNOW_ROADS else {}) :: { any } do
				for k = 2, #road do
					local a, b = mapPos(P, road[k - 1][1], road[k - 1][2]), mapPos(P, road[k][1], road[k][2])
					local dx, dy = b.X.Scale - a.X.Scale, (b.Y.Scale - a.Y.Scale) / MAP_ASPECT
					Ui.new("Frame", { Name = "Road", AnchorPoint = Vector2.new(0.5, 0.5), Position = a:Lerp(b, 0.5), Size = UDim2.new(math.sqrt(dx * dx + dy * dy), 3, 0, 4), Rotation = math.deg(math.atan2(dy, dx)), BackgroundColor3 = Color3.fromHex(if region.id == "snow" then "#8b9bad" else "#ffffff"), BorderSizePixel = 0, Parent = plainMap })
				end
			end
		else
			local L = P.landscape()
			-- The land: the cliffs round the world's edge, the farmland inside them, the mountains'
			-- band, then the towns' plain. (The cliffs' foot is about 400 in from the edge: the camps
			-- stand at it, so their pins sit right by the grey.)
			worldRect(P, plainMap, "Cliffs", 0, 0, L.REACH * 2, L.REACH * 2, "#a8a29a", 0.04)
			worldRect(P, plainMap, "Farmland", 0, 0, (L.REACH - 400) * 2, (L.REACH - 400) * 2, "#cfe2a2", 0.03)
			worldRect(P, plainMap, "Country", 0, 0, L.COUNTRY * 2, L.COUNTRY * 2, "#93c27f", 0.06)
			worldRect(P, plainMap, "Towns", 0, 0, L.INNER * 2, L.INNER * 2, "#bfe2a9", 0.02)
			-- The ring roads, the Country Loop and the Farm Loop.
			for r = 0, L.RINGS do
				local h = (r + 0.5) * L.PITCH
				local ring = worldRect(P, plainMap, "Ring", 0, 0, h * 2, h * 2, nil, 0.02)
				Ui.stroke(2, Color3.new(1, 1, 1), 0.15).Parent = ring
			end
			for _, loop in { { L.BRIDGE.x, 560 }, { L.FARM_LOOP, 900 } } do
				local f = worldRect(P, plainMap, "Loop", 0, 0, loop[1] * 2, loop[1] * 2, nil, loop[2] / (loop[1] * 2))
				Ui.stroke(2, Color3.fromHex("#ffffff"), 0.05).Parent = f
			end
			-- The roads out to them (ring road -> Country Loop -> gorge -> Farm Loop).
			for k, road in L.ROADS do
				if (k >= 2 and k <= 5) or (k > L.FARM_ROAD and k <= L.FARM_ROAD + 4) then
					local a, b = road[1], road[#road]
					mapLine(P, plainMap, a[1], a[2], b[1], b[2], 2, "#ffffff", 0.05)
				end
			end
			-- Downtown Highvale: its square of blocks, streets between.
			local lines = L.CITY_LINES
			local lo, hi = math.min(lines[1], lines[#lines]), math.max(lines[1], lines[#lines])
			local hv = worldRect(P, plainMap, "Highvale", (lo + hi) / 2, (lo + hi) / 2, hi - lo + 60, hi - lo + 60, "#a7b4c2", 0.08)
			for _, line in lines do
				local f = (line - lo + 30) / (hi - lo + 60)
				Ui.new("Frame", { Name = "St", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(f, 0.5), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.25, BorderSizePixel = 0, Parent = hv })
				Ui.new("Frame", { Name = "St", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, f), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.25, BorderSizePixel = 0, Parent = hv })
			end
			-- The highway up to Velora, and the city: its blocks with streets between (u, v lie
			-- square to the map: u across, v up).
			local M = P.metro()
			local hx0, hz0 = M.toWorld(0, M.HIGHWAY_FROM)
			local hx1, hz1 = M.toWorld(0, M.V0)
			mapLine(P, plainMap, lo, lo, hx0, hz0, 3, "#6b7785")
			mapLine(P, plainMap, hx0, hz0, hx1, hz1, 3, "#6b7785")
			local cx, cz = M.toWorld((M.U0 + M.U1) / 2, (M.V0 + M.V1) / 2)
			local city = Ui.new("Frame", {
				Name = "Velora",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = mapPos(P, cx, cz),
				Size = UDim2.fromScale((M.V1 - M.V0 + 80) / MAP_EXT_X, (M.U1 - M.U0 + 80) / MAP_EXT_Y),
				BackgroundColor3 = Color3.fromHex("#98a6b6"),
				BorderSizePixel = 0,
				Parent = plainMap,
			}, { Ui.new("UICorner", { CornerRadius = UDim.new(0.06, 0) }) })
			-- (u runs up the map, v to the right.)
			for _, u in M.U_LINES do
				Ui.new("Frame", { Name = "St", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 1 - (u - M.U0 + 40) / (M.U1 - M.U0 + 80)), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.3, BorderSizePixel = 0, Parent = city })
			end
			for _, v in M.V_LINES do
				Ui.new("Frame", { Name = "St", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale((v - M.V0 + 40) / (M.V1 - M.V0 + 80), 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.3, BorderSizePixel = 0, Parent = city })
			end
		end

		-- Over it, the picture baked from the world itself (tools/worldmap: hills, the lake, the
		-- forests tree by tree, the fields, farmsteads, cliffs, every road, the towns, Velora's
		-- buildings and the Raceway), in tiles so it stays sharp zoomed in, once it's uploaded;
		-- until then a plain drawing of it.
		local land: { GuiObject } = {}
		local art = worldMapArt()
		if art then
			local tiles = (art :: any).tiles
			local cols, rows = (art :: any).cols or 2, (art :: any).rows or 2
			local tiled = main and type(tiles) == "table" and #tiles == cols * rows
			if tiled then
				for _, id in tiles do
					if type(id) ~= "number" or id == 0 then
						tiled = false
					end
				end
			end
			local Pictures: any = nil
			pcall(function()
				Pictures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pictures"))
			end)
			local function picture(name: string, key: string, id: number, pos: UDim2, size: UDim2): ImageButton
				local img = Ui.new("ImageButton", { Name = name, AutoButtonColor = false, BackgroundTransparency = 1, Position = pos, Size = size, ScaleType = Enum.ScaleType.Stretch, ZIndex = 2, Parent = area }) :: ImageButton
				img:SetAttribute("Key", key)
				img:SetAttribute("NoMotion", true)
				img:SetAttribute("PicId", id)
				if Pictures then
					pcall(Pictures.set, img, "Image", id)
				end
				table.insert(land, img)
				return img
			end
			if tiled then
				-- (Each tile carries a 2-pixel rim of its neighbours, cut off here, so no seam shows.)
				local bleed = (art :: any).bleed or 0
				local tw, th = (art :: any).tileW or 1024, (art :: any).tileH or 820
				for i, id in tiles do
					local col, row = (i - 1) % cols, (i - 1) // cols
					local img = picture(`Land{i}`, `worldmap:tile{i}`, id, UDim2.fromScale(col / cols, row / rows), UDim2.fromScale(1 / cols, 1 / rows))
					if bleed > 0 then
						img.ImageRectOffset = Vector2.new(bleed, bleed)
						img.ImageRectSize = Vector2.new(tw - bleed * 2, th - bleed * 2)
					end
				end
			elseif main then
				picture("Land", "worldmap:map", (art :: any).id, UDim2.new(), UDim2.fromScale(1, 1))
			else
				local lands = (art :: any).regions
				local id = if type(lands) == "table" then lands[region.id] else nil
				if type(id) == "number" and id ~= 0 then
					picture("Land", `worldmap:{region.id}`, id, UDim2.new(), UDim2.fromScale(1, 1))
				end
			end
			-- The drawing underneath goes once every piece of the picture is in (and drawn).
			local pieces = table.clone(land)
			task.spawn(function()
				while plainMap.Parent and #pieces > 0 do
					local all = true
					for _, g in pieces do
						local ok, loaded = pcall(function()
							return (g :: ImageButton).IsLoaded
						end)
						-- (Shown as the decal's own id it never draws, whatever IsLoaded says: wait for the
						-- server's look-up of the image inside it, too.)
						local swapped = workspace:GetAttribute(`Splash{g:GetAttribute("PicId")}`) ~= nil
						if not (ok and loaded == true and swapped) then
							all = false
						end
					end
					if all then
						plainMap.Visible = false
						return
					end
					task.wait(0.25)
				end
			end)
		end

		-- Where you are (world x, z), or nil.
		local function myXZ(): Vector2?
			local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local at = root.CFrame.Position
				return Vector2.new(at.X, at.Z)
			end
			return nil
		end

		-- The pins: the hub, then each place. Tap to go. Each pin's spot is a point of the map
		-- (sx, sy: 0-1), so it rides along as the map drags and zooms; its name is laid out again
		-- whenever the zoom changes.
		-- (o.find: a place they searched for, client/Popups/MapFind: a pin of its own, in place of any the
		-- map has there already.)
		local finding: any? = if o.find and o.find.region == region.id then o.find else nil
		local function findIs(kind: string, id: string): boolean
			return finding ~= nil and finding.id == `find:{kind}:{id}`
		end
		type PinE = { id: string, holder: GuiButton, label: TextLabel, text: string, sx: number, sy: number, x: number, z: number, spot: Vector2?, named: Rect? }
		local placed: { PinE } = {}
		local hovered: { [string]: boolean } = {}
		local layout: () -> () = function() end
		local function pin(id: string, icon: string, x: number, z: number, label: string, onGo: () -> ())
			local at = mapPos(P, x, z)
			local holder = Ui.new("TextButton", {
				Name = `Pin{id}`,
				Text = "",
				AutoButtonColor = false,
				AnchorPoint = Vector2.new(0.5, 1),
				Position = at,
				Size = UDim2.fromOffset(40, 46),
				BackgroundTransparency = 1,
				ZIndex = 5,
				Parent = area,
			}) :: TextButton
			local disc = Ui.new("Frame", { Name = "Disc", Size = UDim2.fromOffset(40, 40), BackgroundColor3 = if id == "find" then Color3.fromHex("#ffd23f") else Ui.WHITE, ZIndex = 5, Parent = holder }, {
				Ui.round(),
				Ui.stroke(3, Color3.fromHex("#5e35b1")),
			})
			Ui.glyph(disc, icon, 24, 6)
			-- The point under the disc, down to the spot.
			Ui.new("Frame", { Name = "Tip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(20, 40), Size = UDim2.fromOffset(10, 10), Rotation = 45, BackgroundColor3 = Color3.fromHex("#5e35b1"), BorderSizePixel = 0, ZIndex = 4, Parent = holder })
			-- Its name (placed by layout below, clear of the other pins and names, or hidden).
			local text = Ui.text({ Name = "Label", Text = label, TextSize = 18, Stroke = 2, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0, 20, 0, -21), Size = UDim2.fromOffset(190, 21), ZIndex = 6, Parent = holder })
			table.insert(placed, { id = id, holder = holder, label = text, text = label, sx = at.X.Scale, sy = at.Y.Scale, x = x, z = z })
			holder.Activated:Connect(onGo)
			-- Pointing at a pin names it, whatever the zoom.
			holder.MouseEnter:Connect(function()
				hovered[id] = true
				layout()
			end)
			holder.MouseLeave:Connect(function()
				hovered[id] = nil
				layout()
			end)
			return holder
		end
		-- (What a tap on a quest, a clue or a place you can't warp to does: its card. Set below.)
		local choose: (h: any?) -> () = function() end
		if main and not (finding and finding.id == "find:hub") then
			pin("hub", "⛲", 0, 0, "Hub", function()
				go("hub", "the hub")
			end)
		end
		for _, p in P.LIST do
			-- (A land's own map has the pin where you'd land; the main one where the way there is.)
			local at = if main then { x = p.pinX or p.x, z = p.pinZ or p.z } elseif p.id == region.place then P.spot(p.id) else nil
			if p.pin and at and not findIs("place", p.id) then
				pin(p.id, p.icon, at.x, at.z, p.name, function()
					if p.id == "raceway" then
						go("raceway", "the Cartopia Raceway")
					elseif p.id == "mangokey" and not found(p.id) then
						-- (Its pin stands at the Seaport's ferry terminal: the way there.)
						choose({ id = p.id, icon = p.icon, name = p.name, text = "Take the ferry from the Seaport once, then you can warp there.", x = at.x, z = at.z })
					elseif not found(p.id) then
						-- A city warps you only once you've driven there.
						choose({ id = p.id, icon = p.icon, name = p.name, text = "Drive there once, then you can warp there.", x = at.x, z = at.z })
					else
						go(`place:{p.id}`, p.name)
					end
				end)
			end
		end

		if finding then
			local h = finding
			pin("find", h.icon, h.mx, h.mz, h.name, function()
				Sfx.click()
				choose(h)
			end)
		end

		-- The Side Quests (shared/SideQuests): a ❗ at each giver with a quest to give or finish, a 📜
		-- where a quest under way wants you next. Tap one for who, what and where. (Secret ones
		-- have no pins: they're found by their clues.) Close ones share one badge until zoomed in.
		type QuestE = { id: string, icon: string, name: string, text: string, x: number, z: number, r: number?, timed: boolean? }
		local quests: { QuestE } = {}
		for _, h in mapHints() do
			if h.region == region.id then
				table.insert(quests, h)
			end
		end
		-- The secrets under way: a soft purple circle round where the next clue is (shared/SideQuests
		-- searchArea: set off from the spot, so it's a place to search, not a pin), only once that
		-- secret's started; one for each thing still to find where a step wants several (shared/MapHints).
		-- Its 🔍 badge opens the clue's card. Under the pins; drawn to the world's
		-- scale, so it grows as they zoom in (zoomed out, layout hides it while it's under MAP_RING_MIN).
		local searchLayer = Ui.new("Frame", { Name = "Search", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = area })
		local rings: { [string]: Frame } = {}
		for _, h in quests do
			if not h.r then
				continue
			end
			local ring = Ui.new("Frame", {
				Name = `Search{h.id}`,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = mapPos(P, h.x, h.z),
				Size = UDim2.fromScale(2 * h.r / region.ext, 2 * h.r / region.ext * MAP_ASPECT),
				BackgroundColor3 = Color3.fromHex("#9575cd"),
				BackgroundTransparency = 0.5,
				ZIndex = 3,
				Parent = searchLayer,
			}, {
				Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				Ui.stroke(3, Color3.fromHex("#673ab7"), 0.05),
				Ui.new("UISizeConstraint", { MinSize = Vector2.new(46, 46) }),
				Ui.new("UIAspectRatioConstraint", { AspectRatio = 1 }),
			})
			rings[h.id] = ring
			-- (A slow breath, so it reads as "somewhere round here".)
			TweenService:Create(ring, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { BackgroundTransparency = 0.68 }):Play()
		end

		-- GUIDE ME's way there (client/GuideMe), as Velora's map draws its own: violet with a white edge.
		local routeLayer = Ui.new("Frame", { Name = "Route", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = area })
		local function paintRoute()
			routeLayer:ClearAllChildren()
			if not GuideMe.id() then
				return
			end
			-- (Only the points that show: a bend, or every so far.)
			local pts: { Vector2 } = {}
			local rest = CityGps.remaining()
			for k, p in rest do
				local px, py = Regions.point(region, p[1], p[2])
				local v = Vector2.new(px, py / MAP_ASPECT)
				if #pts == 0 or k == #rest or (v - pts[#pts]).Magnitude > 0.006 then
					table.insert(pts, v)
				end
			end
			for pass = 1, 2 do
				for k = 2, #pts do
					local a, b = pts[k - 1], pts[k]
					local mid, d = (a + b) / 2, b - a
					if mid.X < -0.1 or mid.X > 1.1 or mid.Y < -0.1 or mid.Y > 1 then
						continue
					end
					Ui.new("Frame", {
						Name = "Way",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(mid.X, mid.Y * MAP_ASPECT),
						Size = UDim2.new(d.Magnitude, 4, 0, if pass == 1 then 9 else 5),
						Rotation = math.deg(math.atan2(d.Y, d.X)),
						BackgroundColor3 = if pass == 1 then Ui.WHITE else CityGps.COLOR,
						BorderSizePixel = 0,
						ZIndex = pass,
						Parent = routeLayer,
					}, { Ui.round() })
				end
			end
		end
		paintRoute()
		table.insert(conns, CityGps.changed.Event:Connect(paintRoute))
		local questLayer = Ui.new("Frame", { Name = "Quests", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = area })

		-- The farms round the Farm Loop (shared/Places.FARMS, Kegan 2026-12-18: quests name farms,
		-- so you must be able to find one): a small disc with the farm's giant figure in its barn's
		-- colour, its name once zoomed in (or near you, or pointed at). Tap one for its name and
		-- how to know it from the road. Zoomed out too far for the discs to sit apart, they hide.
		-- The same small discs mark the places without a pin: the secrets you've found and the city's
		-- other warp spots (once zoomed in; tap to go), and every sight on a land's own map (tap for its
		-- card, with the nearest warp).
		type FarmE = { id: string, holder: GuiButton, label: TextLabel, text: string, sx: number, sy: number, x: number, z: number, named: Rect?, on: boolean, farm: boolean }
		local farmMarks: { FarmE } = {}
		local farmLayer = Ui.new("Frame", { Name = "Farms", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = area })
		local farmGap = math.huge -- studs between the two closest farms
		do
			local list = if main then P.FARMS or {} else {}
			for i, a in list do
				for j = i + 1, #list do
					local b = list[j]
					farmGap = math.min(farmGap, math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2))
				end
			end
			local FarmProps: any = nil
			pcall(function()
				FarmProps = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FarmProps"))
			end)
			local function mark(m: { [string]: any }, paint: string, farm: boolean, onTap: () -> ())
				local at = mapPos(P, m.x, m.z)
				local holder = Ui.new("TextButton", {
					Name = `Farm{m.id}`,
					Text = "",
					AutoButtonColor = false,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = at,
					Size = UDim2.fromOffset(FARM_DISC, FARM_DISC),
					BackgroundColor3 = Ui.WHITE,
					ZIndex = 4,
					Parent = farmLayer,
				}, {
					Ui.round(),
					Ui.stroke(2.5, Color3.fromHex(paint)),
				}) :: TextButton
				Ui.glyph(holder, m.icon, 15, 4)
				local text = Ui.text({ Name = "Label", Text = m.name, TextSize = FARM_NAME, Stroke = 2, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0, 0), Size = UDim2.fromOffset(160, FARM_NAME + 3), ZIndex = 4, Visible = false, Parent = farmLayer })
				local e: FarmE = { id = m.id, holder = holder, label = text, text = m.name, sx = at.X.Scale, sy = at.Y.Scale, x = m.x, z = m.z, on = false, farm = farm }
				table.insert(farmMarks, e)
				holder.Activated:Connect(function()
					Sfx.click()
					onTap()
				end)
				holder.MouseEnter:Connect(function()
					hovered[m.id] = true
					layout()
				end)
				holder.MouseLeave:Connect(function()
					hovered[m.id] = nil
					layout()
				end)
			end
			-- (First come, first shown where they're close: the secrets found, then the warp spots.)
			for _, sec in P.SECRETS or {} do
				local sp = if found(sec.id) then P.secretSpot(sec.id) else nil
				if sp and not sp.deep and Regions.at(sp.x, sp.z).id == region.id and not findIs("secret", sec.id) then
					mark({ id = sec.id, icon = sec.icon, name = sec.name, x = sp.x, z = sp.z }, "#5e35b1", false, function()
						go(`secret:{sec.id}`, sec.name)
					end)
				end
			end
			for _, p in P.LIST do
				if p.pin or p.farm or Regions.at(p.x, p.z).id ~= region.id or findIs("place", p.id) then
					continue
				end
				if p.warp and P.spot(p.id) and found(p.id) then
					mark(p, "#5e35b1", false, function()
						go(`place:{p.id}`, p.name)
					end)
				elseif not main then
					mark(p, "#8d6e63", false, function()
						choose({ id = p.id, icon = p.icon, name = p.name, text = p.sub, x = p.x, z = p.z })
					end)
				end
			end
			for _, fp in list do
				if findIs("place", fp.id) then
					continue
				end
				local paint = if FarmProps and fp.farm then FarmProps.look(fp.farm.kind, fp.farm.seed).paint.c else "#8d6e63"
				mark(fp, paint, true, function()
					choose({ id = fp.id, icon = fp.icon, name = fp.name, text = fp.sub, x = fp.x, z = fp.z })
				end)
			end
		end

		-- Zooming: to `z` (1 to maxZoom) keeping the map point under (vx, vy) of the card
		-- where it is (the card's middle by default).
		local function zoomTo(z: number, vx: number?, vy: number?, animate: boolean?)
			local v = viewSize()
			local px, py = vx or v.X / 2, vy or v.Y / 2
			local _, left, top = frame()
			local mx, my = (px - left) / AW, (py - top) / AH
			zoom = math.clamp(z, 1, maxZoom)
			local baseW = math.min(v.X, v.Y * MAP_ASPECT)
			local nw, nh = baseW * zoom, baseW * zoom / MAP_ASPECT
			fx, fy = mx + (v.X / 2 - px) / nw, my + (v.Y / 2 - py) / nh
			place(animate)
			layout()
		end
		-- Zoomed in on a map point (0-1), in the middle of the card.
		local function lookAt(sx: number, sy: number, z: number, still: boolean?)
			fx, fy = sx, sy
			zoom = math.clamp(z, 1, maxZoom)
			place(not still)
			layout()
		end

		-- The compass's corner, and the zoom buttons' (in the card's own units), kept clear of names
		-- and quest badges.
		local COMPASS = 118
		-- What the quest badges mean (the big map only: a new player saw a dozen "!" and no key,
		-- phone play-through 2026-12-21), along the card's top-left corner. Sized here so names,
		-- badges and pins keep clear of it as they do of the compass.
		local LEGEND = { { "❗", "Side quest", "#ffd23f", "#7a4a00" }, { "📜", "Your quest", "#ffffff", "#7a4a00" }, { "🔍", "Secret clue", "#ede7f6", "#5e35b1" } }
		for _, q in quests do
			if q.icon == "⭐" then
				table.insert(LEGEND, 1, { "⭐", "Story", "#ffffff", "#7a4a00" })
				break
			end
		end
		local LEGEND_TEXT, LEGEND_DOT, LEGEND_GAP, LEGEND_PAD = 16, 24, 12, 6 -- (the first dot sits in the pill's round end, as far in from every side)
		local legendW = LEGEND_PAD
		for _, it in LEGEND do
			legendW += LEGEND_DOT + 5 + math.ceil(Ui.textWidth(it[2], LEGEND_TEXT)) + LEGEND_GAP
		end
		legendW += 10 - LEGEND_GAP
		local LEGEND_H = LEGEND_DOT + 2 * 6
		-- The card of the quest, clue or place tapped (client/Popups/ClueCard): along the bottom between the
		-- compass and the zoom buttons, or along the top when what it's about is down there.
		local chosen: any? = nil
		local info: TextButton? = nil
		local infoBox: Rect? = nil -- (in the card's own units)
		local infoTop = false
		local friendly = false -- whether the friends' line is up (the big map: along the top, under the count)
		local FRIENDS = "👫 Tap a friend on the map to warp to them!"
		-- How much of this land you've found (client/Popups/FoundList): the button across from the
		-- legend, and the list of areas it opens under it (the zoom buttons step aside for that).
		local counts = if big then FoundList.counts() else nil
		local FOUND_TOP = 10
		local foundList: GuiObject? = nil
		local foundBox: Rect? = nil -- (the open list, in the card's own units: pins and names step aside)
		local showFound: (on: boolean) -> () = function() end
		local function cardBoxes(left: number, top: number, v: Vector2): { Rect }
			local out = { Rect.new(-left - 10, v.Y - COMPASS - top - 10, COMPASS - left + 10, v.Y - top + 10) }
			table.insert(out, Rect.new(v.X - 70 - left, v.Y - 133 - top, v.X - left, v.Y - top))
			if foundBox then
				table.insert(out, Rect.new(foundBox.Min.X - left, foundBox.Min.Y - top, foundBox.Max.X - left, foundBox.Max.Y - top))
			end
			return out
		end
		local function overlap(a: Rect, b: Rect): number
			local w = math.min(a.Max.X, b.Max.X) - math.max(a.Min.X, b.Min.X)
			local h = math.min(a.Max.Y, b.Max.Y) - math.max(a.Min.Y, b.Min.Y)
			return if w > 0 and h > 0 then w * h else 0
		end
		local TextService = game:GetService("TextService")
		local widths: { [string]: number } = {}
		local function nameWidth(text: string): number
			local w = widths[text]
			if not w then
				local okW, size = pcall(function()
					return TextService:GetTextSize(text, 18, Enum.Font.LuckiestGuy, Vector2.new(400, 40))
				end)
				w = math.max(if okW and size then size.X else 0, #text * 11) + 8
				widths[text] = w
			end
			return w :: number
		end

		local badges: { { gui: GuiObject, box: Rect, on: PinE? } } = {}
		-- (The quests' and clues' tags on the pins they stand by: over the pins.)
		local tagLayer = Ui.new("Frame", { Name = "Tags", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = area })
		-- Pins and badges that slide under the compass or the buttons in the corners hide there
		-- (no overlaps, ever), and come back as the map moves on.
		shade = function(left: number, top: number, v: Vector2)
			local controls = {
				Rect.new(6, v.Y - COMPASS, COMPASS, v.Y - 6),
				if big then Rect.new(v.X - 66, v.Y - 129, v.X - 8, v.Y - 8) else Rect.new(v.X - 66, v.Y - 66, v.X - 8, v.Y - 8),
			}
			if infoBox then
				table.insert(controls, infoBox)
			end
			if foundBox then
				table.insert(controls, foundBox)
			end
			if big and friendly and not infoTop then
				table.insert(controls, Rect.new(v.X - 24 - Ui.textWidth(FRIENDS, 20), FOUND_TOP - 4, v.X - 6, FOUND_TOP + 30))
			end
			local function clear(r: Rect): boolean
				local at = Rect.new(r.Min.X + left, r.Min.Y + top, r.Max.X + left, r.Max.Y + top)
				for _, c in controls do
					if overlap(at, c) > 0 then
						return false
					end
				end
				return true
			end
			for _, e in placed do
				local sp = e.spot
				if sp then
					e.holder.Visible = clear(Rect.new(sp.X - 20, sp.Y - 46, sp.X + 20, sp.Y))
					e.label.Visible = e.named ~= nil and clear(e.named :: Rect)
				end
			end
			for _, b in badges do
				b.gui.Visible = clear(b.box) and (b.on == nil or b.on.holder.Visible)
			end
			for _, e in farmMarks do
				if e.on then
					local sx, sy = e.sx * AW, e.sy * AH
					local r = FARM_DISC / 2
					e.holder.Visible = clear(Rect.new(sx - r, sy - r, sx + r, sy + r))
					e.label.Visible = e.named ~= nil and clear(e.named :: Rect)
				end
			end
		end

		-- Lays the pins, their names and the quest badges out for the zoom now. No pin over another,
		-- and no name over a pin or another name (Kegan's rule: no overlaps, ever): pins closer than
		-- a disc are eased apart; a name shows for the main places, places near you, any pin you
		-- point at, and every place once zoomed in, and takes the first clear side of its pin, or
		-- stays hidden if none is clear.
		layout = function()
			local v, left, top = frame()
			local spots: { Vector2 } = {}
			for i, e in placed do
				spots[i] = Vector2.new(e.sx * AW, e.sy * AH)
			end
			-- (Zoomed out: the place searched for, the main places, then the rest where there's room.)
			local up: { boolean } = {}
			for turn = 1, 3 do
				for i, e in placed do
					if (if e.id == "find" then 1 elseif MAP_MAJOR[e.id] then 2 else 3) ~= turn then
						continue
					end
					up[i] = true
					if not allNamed(zoom) then
						for j = 1, #placed do
							if j ~= i and up[j] and (spots[j] - spots[i]).Magnitude < MAP_PIN_GAP then
								up[i] = false
								break
							end
						end
					end
				end
			end
			local GAP = 46
			for _ = 1, 30 do
				local moved = false
				for i = 1, #spots do
					for j = i + 1, #spots do
						local d = spots[j] - spots[i]
						if up[i] and up[j] and d.Magnitude < GAP then
							local push = (if d.Magnitude > 0.01 then d.Unit else Vector2.new(1, 0)) * (GAP - d.Magnitude) / 2
							-- (A place searched for stays put: the other one makes all the room.)
							spots[i] -= push * (if placed[i].id == "find" then 0 elseif placed[j].id == "find" then 2 else 1)
							spots[j] += push * (if placed[j].id == "find" then 0 elseif placed[i].id == "find" then 2 else 1)
							moved = true
						end
					end
				end
				if not moved then
					break
				end
			end
			local boxes: { Rect } = {}
			for i, e in placed do
				local s = spots[i]
				e.holder.Position = UDim2.new(e.sx, s.X - e.sx * AW, e.sy, s.Y - e.sy * AH)
				e.spot = if up[i] then s else nil
				e.named = nil
				e.holder.Visible = up[i]
				-- (An empty box for one that's waiting: the others keep their places in the list.)
				boxes[i] = if up[i] then Rect.new(s.X - 20, s.Y - 46, s.X + 20, s.Y - 6) else Rect.new(0, 0, 0, 0)
			end
			local hard = #boxes -- (boxes up to here are pins: a name over one is worse)
			for _, b in cardBoxes(left, top, v) do
				table.insert(boxes, b)
			end
			local here = myXZ()
			if here then
				local at = mapPos(P, here.X, here.Y)
				local yx, yy = at.X.Scale * AW, at.Y.Scale * AH
				table.insert(boxes, Rect.new(yx - 10, yy - 10, yx + 10, yy + 10))
			end
			-- The quest badges. Ones by a pin share a tag on its shoulder; others closer than CLUSTER (on the
			-- card, at this zoom) share one badge with how many; zoomed all the way in each has its own,
			-- nudged clear of the pins.
			questLayer:ClearAllChildren()
			tagLayer:ClearAllChildren()
			table.clear(badges)
			local R = 17
			local deep = zoom >= maxZoom - 0.01
			local pts: { Vector2 } = {}
			for k, q in quests do
				local at = mapPos(P, q.x, q.z)
				pts[k] = Vector2.new(at.X.Scale * AW, at.Y.Scale * AH)
				local ring = rings[q.id]
				if ring then
					ring.Visible = zoom >= MAP_NAMES_ZOOM or 2 * (q.r or 0) / region.ext * AW >= MAP_RING_MIN or (chosen ~= nil and chosen.id == q.id)
				end
			end
			-- (After Dark's 🌙 and the storm's 🌪️ never share: they're on now only. Nor the one whose card is
			-- up, nor a clue whose circle shows: its 🔍 sits in it.)
			local function shares(q: QuestE): boolean
				local ring = rings[q.id]
				return not deep and not (ring ~= nil and ring.Visible) and q.icon ~= "🌙" and q.icon ~= "🌪️" and not (chosen ~= nil and chosen.id == q.id)
			end
			-- Draws the badge for these quests, its middle at (cx, cy). Clues are counted apart from quests, so
			-- one never hides behind a ❗.
			local function split(g: { number }): ({ number }, { number })
				local asks, clues = {}, {}
				for _, k in g do
					table.insert(if quests[k].icon == "🔍" then clues else asks, k)
				end
				return asks, clues
			end
			local function segWidth(n: number): number
				return if n == 0 then 0 elseif n == 1 then 24 else 44
			end
			local function widthOf(g: { number }): number
				local asks, clues = split(g)
				return math.max(28, segWidth(#asks) + segWidth(#clues) + 4)
			end
			local function badge(name: string, g: { number }, cx: number, cy: number, parent: Instance, on: PinE?)
				local asks, clues = split(g)
				local w = widthOf(g)
				local icon = "🔍"
				if #asks > 0 then
					-- (One wears its own icon; several the story's ⭐ first, then a new quest's ❗.)
					icon = quests[asks[1]].icon
					for _, k in asks do
						local i = quests[k].icon
						if i == "⭐" or (i == "❗" and icon ~= "⭐") then
							icon = i
						end
					end
				end
				local moon = icon == "🌙"
				local holder = Ui.new("TextButton", {
					Name = name,
					Text = "",
					AutoButtonColor = false,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(cx / AW, cy / AH),
					Size = UDim2.fromOffset(w, 28),
					BackgroundColor3 = Color3.fromHex(if icon == "❗" then "#ffd23f" elseif icon == "🔍" then "#ede7f6" elseif moon then "#1a2340" else "#ffffff"),
					ZIndex = 4,
					Parent = parent,
				}, {
					Ui.round(),
					Ui.stroke(2.5, Color3.fromHex(if icon == "🔍" then "#5e35b1" elseif moon then "#29d8ff" else "#7a4a00")),
				})
				table.insert(badges, { gui = holder, box = Rect.new(cx - w / 2 - 3, cy - R, cx + w / 2 + 3, cy + R), on = on })
				local x = (w - segWidth(#asks) - segWidth(#clues)) / 2
				for _, seg in { { icon, #asks }, { "🔍", #clues } } do
					local mark, n = seg[1] :: string, seg[2] :: number
					if n == 0 then
						continue
					end
					local clue = mark == "🔍"
					if clue and #asks > 0 then
						-- (A clue beside quests keeps its own lilac.)
						Ui.new("Frame", { Name = "Clue", Position = UDim2.new(0, x, 0.5, -12), Size = UDim2.fromOffset(segWidth(n), 24), BackgroundColor3 = Color3.fromHex("#ede7f6"), ZIndex = 4, Parent = holder }, { Ui.round() })
					end
					Ui.glyph(holder, mark, 16, 5, UDim2.new(0, x + 12, 0.5, 0))
					if n > 1 then
						Ui.text({ Name = "Count", Text = tostring(n), TextSize = 19, TextColor3 = Color3.fromHex(if clue then "#5e35b1" else "#7a4a00"), Position = UDim2.new(0, x + 21, 0.5, -12), Size = UDim2.fromOffset(20, 24), ZIndex = 5, Parent = holder })
					end
					x += segWidth(n)
				end
				-- Tap: the one's card, or zoom in there until they part (the small map opens the big one).
				holder.Activated:Connect(function()
					Sfx.click()
					if #g == 1 then
						choose(quests[g[1]])
						return
					end
					local c = Vector2.zero
					for _, k in g do
						c += pts[k]
					end
					c /= #g
					-- (Far enough in to part them; two at the very same spot, all the way.)
					local want = zoom * 2
					for n, k in g do
						local near = if on and on.spot then (pts[k] - on.spot).Magnitude else math.huge
						for m = n + 1, #g do
							near = math.min(near, (pts[g[m]] - pts[k]).Magnitude)
						end
						want = math.max(want, zoom * (MAP_CLUSTER + 6) / math.max(near, 1))
					end
					if big then
						lookAt(c.X / AW, c.Y / AH, math.max(want, 2))
					elseif o.onExpand then
						o.onExpand(c.X / AW, c.Y / AH, 2.2, region.id)
					end
				end)
			end
			local taken: { [number]: boolean } = {}
			-- By a pin: on it.
			local tags: { [number]: { number } } = {}
			for k, q in quests do
				if not shares(q) then
					continue
				end
				local best, bestD = nil, MAP_FOLD
				for i, e in placed do
					if e.spot then
						local d = math.min((pts[k] - spots[i]).Magnitude, (pts[k] - spots[i] + Vector2.new(0, 26)).Magnitude)
						if d < bestD then
							best, bestD = i, d
						end
					end
				end
				if best then
					taken[k] = true
					local t = tags[best] or {}
					table.insert(t, k)
					tags[best] = t
				end
			end
			for i, e in placed do
				local g = tags[i]
				if not g then
					continue
				end
				-- (Its right shoulder, or its left when another pin or the map's edge is there.)
				local w = widthOf(g)
				local s = spots[i]
				local cy = s.Y - 46
				local cx = s.X + 11 + w / 2
				for _, side in { 1, -1 } do
					local x = s.X + side * (11 + w / 2)
					local r = Rect.new(x - w / 2 - 3, cy - R, x + w / 2 + 3, cy + R)
					local ok = r.Min.X > 0 and r.Max.X < AW
					for j, b in boxes do
						if j ~= i and overlap(r, b) > 0 then
							ok = false
						end
					end
					if ok then
						cx = x
						break
					end
				end
				table.insert(boxes, Rect.new(cx - w / 2 - 4, cy - R - 1, cx + w / 2 + 4, cy + R + 1))
				badge(if #g == 1 then `Quest{quests[g[1]].id}` else `Group{e.id}`, g, cx, cy, tagLayer, e)
			end
			-- The most crowded pins name themselves first, while there's room round them; the main
			-- places before the rest.
			local order = {}
			local crowd = {}
			for i, e in placed do
				table.insert(order, i)
				crowd[i] = if MAP_MAJOR[e.id] then 100 else 0
				for j = 1, #placed do
					if j ~= i and (spots[j] - spots[i]).Magnitude < 130 then
						crowd[i] += 1
					end
				end
			end
			table.sort(order, function(a, b)
				if hovered[placed[a].id] ~= hovered[placed[b].id] then
					return hovered[placed[a].id] == true
				end
				if crowd[a] ~= crowd[b] then
					return crowd[a] > crowd[b]
				end
				return a < b
			end)
			-- (The main places' names, and a pointed-at one's, before the loose badges; the others' after.)
			local function nameThem(first: boolean)
				for _, i in order do
					local e = placed[i]
					local s = spots[i]
					if (hovered[e.id] == true or MAP_MAJOR[e.id] == true) ~= first then
						continue
					end
					if not e.spot then
						e.label.Visible = false
						continue
					end
					local near = here ~= nil and (Vector2.new(e.x, e.z) - (here :: Vector2)).Magnitude < MAP_NEAR
					local wanted = hovered[e.id] or MAP_MAJOR[e.id] or near or allNamed(zoom)
					e.named = nil
					if not wanted then
						e.label.Visible = false
						continue
					end
					local w = nameWidth(e.text)
					-- (left, top) of the name for each side, in the map's units.
					local sides = {
						{ "over", s.X - w / 2, s.Y - 69 },
						{ "under", s.X - w / 2, s.Y + 3 },
						{ "right", s.X + 22, s.Y - 37 },
						{ "left", s.X - 22 - w, s.Y - 37 },
						{ "right", s.X + 18, s.Y - 62 },
						{ "left", s.X - 18 - w, s.Y - 62 },
						{ "right", s.X + 18, s.Y - 12 },
						{ "left", s.X - 18 - w, s.Y - 12 },
					}
					-- (A name over or under its pin slides along to stay on the map.)
					for _, side in sides do
						if side[1] == "over" or side[1] == "under" then
							side[2] = math.clamp(side[2], 0, math.max(0, AW - w))
						end
					end
					local best, bestScore, bestHit = sides[1], math.huge, math.huge
					for k, side in sides do
						local r = Rect.new(side[2], side[3], side[2] + w, side[3] + 21)
						local hit = 0
						for j, b in boxes do
							if j ~= i then
								hit += overlap(r, b) * (if j <= hard then 3 else 1)
							end
						end
						local outX = math.max(0, -r.Min.X) + math.max(0, r.Max.X - AW)
						local outY = math.max(0, -r.Min.Y) + math.max(0, r.Max.Y - AH)
						hit += (outX + outY) * 40
						local score = hit + k * 0.01
						if score < bestScore then
							best, bestScore, bestHit = side, score, hit
						end
					end
					-- Nowhere clear: no name (unless you're pointing at it).
					if bestHit > 0 and not hovered[e.id] then
						e.label.Visible = false
						continue
					end
					e.named = Rect.new(best[2], best[3], best[2] + w, best[3] + 21)
					-- (A little room round it: badges and other names touched it edge to edge, and its
					-- outline made them read as one, zoomed in on a phone.)
					table.insert(boxes, Rect.new(best[2] - 4, best[3] - 3, best[2] + w + 4, best[3] + 24))
					-- (The holder's top-left is the disc's: (s.X - 20, s.Y - 46).)
					e.label.Visible = true
					e.label.AnchorPoint = Vector2.new(0, 0)
					e.label.Size = UDim2.fromOffset(w, 21)
					e.label.Position = UDim2.fromOffset(best[2] - (s.X - 20), best[3] - (s.Y - 46))
					e.label.TextXAlignment = if best[1] == "right" then Enum.TextXAlignment.Left elseif best[1] == "left" then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
				end
			end
			nameThem(true)

			-- The rest: on their own, or sharing.
			local function free(cx: number, cy: number, rx: number): boolean
				if cx < rx or cy < R or cx > AW - rx or cy > AH - R then
					return false
				end
				local box = Rect.new(cx - rx, cy - R, cx + rx, cy + R)
				for _, b in boxes do
					if overlap(box, b) > 0 then
						return false
					end
				end
				return true
			end
			local function nudge(cx: number, cy: number, rx: number): (number?, number?)
				if free(cx, cy, rx) then
					return cx, cy
				end
				for r = 8, 120, 6 do
					for k = 0, 15 do
						local a = k / 16 * math.pi * 2
						local nx, ny = cx + math.cos(a) * r, cy + math.sin(a) * r
						if free(nx, ny, rx) then
							return nx, ny
						end
					end
				end
				return nil
			end
			local groups: { { number } } = {}
			for k = 1, #quests do
				if taken[k] then
					continue
				end
				taken[k] = true
				local g = { k }
				if shares(quests[k]) then
					for j = k + 1, #quests do
						if not taken[j] and shares(quests[j]) and (pts[j] - pts[k]).Magnitude < MAP_CLUSTER then
							taken[j] = true
							table.insert(g, j)
						end
					end
				end
				table.insert(groups, g)
			end
			-- (The clues first, so theirs sit in the middle of their own circles.)
			table.sort(groups, function(a, b)
				local ca, cb = quests[a[1]].icon == "🔍", quests[b[1]].icon == "🔍"
				if ca ~= cb then
					return ca
				end
				return a[1] < b[1]
			end)
			for _, g in groups do
				local c = Vector2.zero
				for _, k in g do
					c += pts[k]
				end
				c /= #g
				local rx = widthOf(g) / 2 + 4
				local cx, cy = nudge(c.X, c.Y, rx)
				if not cx or not cy then
					continue
				end
				table.insert(boxes, Rect.new(cx - rx, cy - R - 1, cx + rx, cy + R + 1))
				badge(if #g == 1 then `Quest{quests[g[1]].id}` else `Group{g[1]}`, g, cx, cy, questLayer, nil)
			end
			nameThem(false)

			-- The farms' discs: shown once they sit apart at this zoom, never over a pin or a name;
			-- their names (smaller than the places') on the first clear side, else none.
			local farmsShow = farmGap * AW / region.ext >= FARM_DISC + 8
			for _, e in farmMarks do
				local s = Vector2.new(e.sx * AW, e.sy * AH)
				local r = FARM_DISC / 2
				local disc = Rect.new(s.X - r, s.Y - r, s.X + r, s.Y + r)
				local clear = if e.farm then farmsShow else allNamed(zoom)
				-- (Round it: more room while the map's zoomed out, and none inside a clue's circle there.)
				local far = zoom < MAP_NAMES_ZOOM
				local m = if far then MAP_ROOM else 2
				local room = Rect.new(disc.Min.X - m, disc.Min.Y - m, disc.Max.X + m, disc.Max.Y + m)
				if far and clear then
					for k, q in quests do
						if q.r and (pts[k] - s).Magnitude < q.r / region.ext * AW + r then
							clear = false
							break
						end
					end
				end
				if clear then
					for _, b in boxes do
						if overlap(room, b) > 0 then
							clear = false
							break
						end
					end
				end
				e.holder.Visible = clear
				e.on = clear
				e.named = nil
				e.label.Visible = false
				if clear then
					table.insert(boxes, disc)
				end
			end
			-- (Then their names, once every disc has its place.)
			for _, e in farmMarks do
				if not e.on then
					continue
				end
				local s = Vector2.new(e.sx * AW, e.sy * AH)
				local r = FARM_DISC / 2
				local near = here ~= nil and (Vector2.new(e.x, e.z) - (here :: Vector2)).Magnitude < FARM_NEAR
				if not (hovered[e.id] or near or allNamed(zoom)) then
					continue
				end
				local w = math.max(nameWidth(e.text) * FARM_NAME / 18, 40)
				local hgt = FARM_NAME + 3
				local sides = {
					{ "right", s.X + r + 3, s.Y - hgt / 2 },
					{ "left", s.X - r - 3 - w, s.Y - hgt / 2 },
					{ "over", s.X - w / 2, s.Y - r - 2 - hgt },
					{ "under", s.X - w / 2, s.Y + r + 2 },
				}
				for _, side in sides do
					local nr = Rect.new(side[2], side[3], side[2] + w, side[3] + hgt)
					local hit = nr.Min.X < 0 or nr.Min.Y < 0 or nr.Max.X > AW or nr.Max.Y > AH
					if not hit then
						for _, b in boxes do
							if overlap(nr, b) > 0 then
								hit = true
								break
							end
						end
					end
					if not hit then
						e.named = nr
						table.insert(boxes, nr)
						e.label.Size = UDim2.fromOffset(w, hgt)
						e.label.Position = UDim2.fromScale(side[2] / AW, side[3] / AH)
						e.label.TextXAlignment = if side[1] == "right" then Enum.TextXAlignment.Left elseif side[1] == "left" then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
						e.label.Visible = true
						break
					end
				end
			end

			-- (The chosen one's badge wears a ring.)
			for _, b in badges do
				local st = b.gui:FindFirstChildOfClass("UIStroke")
				if st and chosen and b.gui.Name == `Quest{chosen.id}` then
					st.Thickness = 4
				end
			end
			shade(left, top, v)
		end
		layout()

		-- Puts up the card of a quest, a clue or a place (nil: puts it away). The small map opens the
		-- big one there with it up.
		choose = function(h: any?)
			if h and not big then
				if o.onExpand then
					local px, py = Regions.point(region, h.x, h.z)
					o.onExpand(px, py, 2, region.id, h)
				end
				return
			end
			if h then
				showFound(false)
			end
			if info then
				info:Destroy()
				info = nil
			end
			for id, ring in rings do
				local st = ring:FindFirstChildOfClass("UIStroke")
				if st then
					st.Thickness = if h and h.id == id then 6 else 3
				end
			end
			infoBox, infoTop, chosen = nil, false, h
			if h then
				local v = viewSize()
				local _, _, top = frame()
				local _, py = Regions.point(region, h.mx or h.x, h.mz or h.z)
				infoTop = top + py * AH > v.Y * 0.56
				local x0, x1 = COMPASS + 10, v.X - 78
				local w = math.min(ClueCard.MAX_W, x1 - x0)
				local tall = ClueCard.height(h, w)
				-- (Along the bottom it's between the compass and the buttons; along the top, in the middle.)
				local mid = if infoTop then v.X / 2 else math.clamp(v.X / 2, x0 + w / 2, x1 - w / 2)
				local y0 = if infoTop then 12 else v.Y - 12 - tall
				infoBox = Rect.new(mid - w / 2 - 4, y0 - 4, mid + w / 2 + 4, y0 + tall + 6)
				info = ClueCard.draw(h, w, { Position = UDim2.fromOffset(math.floor(mid - w / 2), math.floor(y0)), ZIndex = 12, Parent = card }, ClueCard.offer(h, found, myXZ()), function(to: string, name: string)
					go(to, name)
				end, function()
					choose(nil)
				end, function()
					if open then
						open:Destroy()
						open = nil
					end
				end)
			end
			layout()
		end

		-- The compass, in the card's bottom-left corner (out past the world's edge, clear of the land).
		-- A working one (Kegan, 2026-12-18: "Compass doesn't work"): like a car's, its top is the way
		-- you're facing (the purple notch), and the dial turns under it as you turn, so the red needle
		-- and N always point to the world's north (-z: the mountain pass side, the Ironcrag rangers'
		-- cliffs), E to +x (the lake, Eagle Rock). Your dot on the map points the same way you face.
		-- Face the way the needle points and you're heading north, wherever the map is turned.
		if big then
			-- (Clipping is square: the picture's corners poked out past the card's round ones. A rim in the
			-- sheet's own blue covers them, then the purple edge again.)
			local rim = Ui.stroke(9, Color3.fromHex("#e9f0fb"))
			local rimmed = Ui.new("Frame", { Name = "Rim", Position = under, Size = rest, BackgroundTransparency = 1, ZIndex = 14, Parent = list }, { Ui.corner(18), rim })
			local edge = Ui.new("Frame", { Name = "Edge", Position = under, Size = rest, BackgroundTransparency = 1, ZIndex = 15, Parent = list }, { Ui.corner(18), Ui.stroke(3, Color3.fromHex("#b39ddb")) })
			local row = Ui.new("Frame", { Name = "KeyRow", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, LEGEND_H), ZIndex = 16, Parent = list })
			card.Destroying:Once(function()
				rimmed:Destroy()
				edge:Destroy()
				row:Destroy()
			end)
			local key = Ui.new("Frame", { Name = "Legend", Size = UDim2.fromOffset(legendW, LEGEND_H), BackgroundColor3 = Ui.WHITE, ZIndex = 8, Parent = row }, {
				Ui.round(),
				Ui.stroke(3, Color3.fromHex("#5e35b1")),
			})
			local x = LEGEND_PAD
			for _, it in LEGEND do
				local dot = Ui.new("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, x, 0.5, 0), Size = UDim2.fromOffset(LEGEND_DOT, LEGEND_DOT), BackgroundColor3 = Color3.fromHex(it[3]), ZIndex = 9, Parent = key }, {
					Ui.round(),
					Ui.stroke(2, Color3.fromHex(it[4])),
				})
				Ui.glyph(dot, it[1], 15, 10)
				x += LEGEND_DOT + 5
				local tw = math.ceil(Ui.textWidth(it[2], LEGEND_TEXT))
				Ui.text({ Name = "Word", Text = it[2], TextSize = LEGEND_TEXT, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(0, tw + 2, 1, 0), ZIndex = 9, Parent = key })
				x += tw + LEGEND_GAP
			end
			FoundList.button(row, FoundList.sum(counts, region.id), LEGEND_H, function()
				showFound(foundList == nil)
			end)
		end
		local compassTurn: (bearing: number) -> () = function() end
		do
			local R = 46 -- the rose's radius
			local rose, turn = Compass.new(card, R, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10), ZIndex = 8 })
			-- The notch at the top: the way you're facing. (On the rim and out: its tip stops at the disc's
			-- edge, clear of the letter that's up there. Kegan, 2026-12-28: "Alignment".)
			Ui.new("Frame", { Name = "Ahead", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, -7), Size = UDim2.fromOffset(10, 10), Rotation = 45, BackgroundColor3 = Color3.fromHex("#5e35b1"), BorderSizePixel = 0, ZIndex = 9, Parent = rose })
			-- (bearing: the way you face, so north sits that much back from the top.)
			compassTurn = function(bearing: number)
				turn(-bearing)
			end
		end

		-- The way you're facing (the camera's, as the screen shows it; looking straight down, the way
		-- the top of the screen points): a bearing, clockwise from north (-z) in degrees, and that way
		-- as a world (x, z) step.
		local function facing(): (number?, number, number)
			local cam = workspace.CurrentCamera
			if not cam then
				return nil, 0, 0
			end
			local cf = cam.CFrame
			local fx, fz = cf.LookVector.X, cf.LookVector.Z
			if fx * fx + fz * fz < 0.04 then
				fx, fz = cf.UpVector.X, cf.UpVector.Z
			end
			if fx * fx + fz * fz < 1e-6 then
				return nil, 0, 0
			end
			return math.deg(math.atan2(fx, -fz)), fx, fz
		end
		local shownBearing: number? = nil
		-- Turns the compass toward the way you face, eased (so a quick camera swing glides).
		local function steer()
			local want = facing()
			if not want then
				return
			end
			if shownBearing == nil then
				shownBearing = want
			else
				local d = ((want - shownBearing + 540) % 360) - 180
				shownBearing = (shownBearing + d * 0.17) % 360
			end
			compassTurn(shownBearing :: number)
		end
		steer()

		-- Round white buttons in the map's own look (the pins' and compass's purple rim).
		local function mapButton(name: string, text: string, pos: UDim2, onTap: () -> ()): TextButton
			local b = Ui.new("TextButton", { Name = name, Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 1), Position = pos, Size = UDim2.fromOffset(50, 50), BackgroundColor3 = Ui.WHITE, ZIndex = 8, Parent = card }, {
				Ui.round(),
				Ui.stroke(3, Color3.fromHex("#5e35b1")),
			}) :: TextButton
			if text == "+" or text == "-" then
				-- (Drawn as bars: crisp in any font, the minus as wide as the plus.)
				local bar = Color3.fromHex("#5e35b1")
				Ui.new("Frame", { Name = "Bar", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(22, 5), BackgroundColor3 = bar, BorderSizePixel = 0, ZIndex = 9, Parent = b }, { Ui.round() })
				if text == "+" then
					Ui.new("Frame", { Name = "Bar2", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(5, 22), BackgroundColor3 = bar, BorderSizePixel = 0, ZIndex = 9, Parent = b }, { Ui.round() })
				end
			else
				Ui.text({ Name = "Label", Text = text, TextSize = 26, Size = UDim2.fromScale(1, 1), ZIndex = 9, Parent = b })
			end
			b.Activated:Connect(function()
				Sfx.click()
				onTap()
			end)
			return b
		end
		local dragging: InputObject? = nil
		-- (Let go of a drag still moving, the map glides on a little: the map's units a second.)
		local glide, lastMove = Vector2.zero, 0
		if big then
			-- + and - in the bottom-right corner (the mouse wheel and a pinch zoom too).
			local plus = mapButton("ZoomIn", "+", UDim2.new(1, -10, 1, -73), function()
				zoomTo(zoom * 1.6, nil, nil, true)
			end)
			local minus = mapButton("ZoomOut", "-", UDim2.new(1, -10, 1, -10), function()
				zoomTo(zoom / 1.6, nil, nil, true)
			end)
			showFound = function(on: boolean)
				if on == (foundList ~= nil) then
					return
				end
				if foundList then
					foundList:Destroy()
					foundList, foundBox = nil, nil
				end
				if on then
					choose(nil)
					foundList = FoundList.open(card, FoundList.rows(o.lands or { [region.id] = true }), counts, FOUND_TOP, viewSize().Y - FOUND_TOP - 10, function(a: any)
						local land = Regions.byId[a.region]
						local sx, sy = 0.5, 0.5
						if a.zoom > 1 then
							sx, sy = Regions.point(land, a.x, a.z)
						end
						if land.id == region.id then
							showFound(false)
							lookAt(sx, sy, a.zoom)
						elseif o.toLand then
							o.toLand(land.id, { sx = sx, sy = sy, zoom = a.zoom })
						end
					end)
				end
				if foundList then
					local w, s = viewSize().X, foundList.Size
					foundBox = Rect.new(w - 10 - s.X.Offset - 5, FOUND_TOP - 5, w, FOUND_TOP + s.Y.Offset + 5)
				end
				plus.Visible, minus.Visible = not on, not on
				layout()
			end
			table.insert(conns, catcher.Activated:Connect(function()
				showFound(false)
			end))

			-- Dragging moves the map (a mouse or one finger); two fingers pinch it.
			local last = Vector3.zero
			local moved = 0 -- how far this press has dragged it: hardly at all is a tap
			local function cardPoint(pos: Vector3): (number, number)
				local s = scaleNow()
				return (pos.X - card.AbsolutePosition.X) / s, (pos.Y - card.AbsolutePosition.Y) / s
			end
			local function begin(input: InputObject)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					if not dragging then
						dragging = input
						last = input.Position
						moved = 0
						glide = Vector2.zero
					end
				end
			end
			local function wheel(input: InputObject)
				if input.UserInputType == Enum.UserInputType.MouseWheel and input.Position.Z ~= 0 then
					local vx, vy = cardPoint(input.Position)
					zoomTo(zoom * (if input.Position.Z > 0 then 1.25 else 1 / 1.25), vx, vy, true)
				end
			end
			for _, g in { catcher :: GuiObject, table.unpack(land) } do
				table.insert(conns, g.InputBegan:Connect(begin))
				table.insert(conns, g.InputChanged:Connect(wheel))
			end
			table.insert(conns, UserInputService.InputChanged:Connect(function(input: InputObject)
				local d = dragging
				if not d then
					return
				end
				local mouse = d.UserInputType == Enum.UserInputType.MouseButton1
				if (mouse and input.UserInputType == Enum.UserInputType.MouseMovement) or (not mouse and input == d) then
					local s = scaleNow()
					local dx, dy = (input.Position.X - last.X) / s, (input.Position.Y - last.Y) / s
					last = input.Position
					moved += math.abs(dx) + math.abs(dy)
					local t = os.clock()
					local dt = math.max(t - lastMove, 1 / 240)
					lastMove = t
					glide = if dt < 0.1 then glide:Lerp(Vector2.new(dx, dy) / dt, 0.4) else Vector2.zero
					fx -= dx / AW
					fy -= dy / AH
					place()
				end
			end))
			table.insert(conns, UserInputService.InputEnded:Connect(function(input: InputObject)
				local d = dragging
				if d and (input == d or (d.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)) then
					dragging = nil
					if os.clock() - lastMove > 0.08 then
						glide = Vector2.zero
					end
					-- (A tap in a clue's circle opens its card; on the open map, puts the card away.)
					if moved < 8 then
						local tx, ty = cardPoint(input.Position)
						local _, left, top = frame()
						local hit, hitD = nil :: any, math.huge
						for _, h in quests do
							if h.r then
								local px, py = Regions.point(region, h.x, h.z)
								local d = math.sqrt((left + px * AW - tx) ^ 2 + (top + py * AH - ty) ^ 2)
								if d < math.max(28, h.r / region.ext * AW) and d < hitD then
									hit, hitD = h, d
								end
							end
						end
						if hit then
							Sfx.click()
							choose(hit)
						elseif chosen then
							choose(nil)
						end
					end
				end
			end))
			local pinchFrom = 1
			local lastLayout = 0
			table.insert(conns, UserInputService.TouchPinch:Connect(function(touches: { Vector2 }, scale: number, _velocity: number, state: Enum.UserInputState)
				if not card.Parent then
					return
				end
				if state == Enum.UserInputState.Begin then
					pinchFrom = zoom
					dragging = nil
					glide = Vector2.zero
					return
				end
				local vx, vy
				if #touches >= 2 then
					local mid = (touches[1] + touches[2]) / 2
					vx, vy = cardPoint(Vector3.new(mid.X, mid.Y, 0))
				end
				local v = viewSize()
				local px, py = vx or v.X / 2, vy or v.Y / 2
				local _, left, top = frame()
				local mx, my = (px - left) / AW, (py - top) / AH
				zoom = math.clamp(pinchFrom * scale, 1, maxZoom)
				local baseW = math.min(v.X, v.Y * MAP_ASPECT)
				fx, fy = mx + (v.X / 2 - px) / (baseW * zoom), my + (v.Y / 2 - py) / (baseW * zoom / MAP_ASPECT)
				place()
				-- (Names and badges follow a few times a second, and once more at the end.)
				if state == Enum.UserInputState.End or os.clock() - lastLayout > 0.12 then
					lastLayout = os.clock()
					layout()
				end
			end))
			-- A new size (a phone turned, the window resized): laid out again.
			table.insert(conns, card:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
				place()
				if chosen then
					choose(chosen)
				else
					layout()
				end
			end))
			if o.focus then
				lookAt(o.focus.sx, o.focus.sy, o.focus.zoom, true)
			end
			if o.pick then
				choose(o.pick)
			end
		else
			-- The small map opens the big one (the 🔍 in its corner).
			mapButton("Bigger", "🔍", UDim2.new(1, -12, 1, -12), function()
				if o.onExpand then
					o.onExpand(fx, fy, 1, region.id)
				end
			end)
		end

		-- The others in this server: friends as their headshot in a green ring with their name,
		-- everyone else a small orange dot (where they are comes from the server: MapAt, as far
		-- players aren't streamed in). Kept up to date while the map is open.
		local others: { [Player]: GuiObject } = {}
		local friendOf: { [number]: boolean } = {}
		-- The squad (server/Squads) shows as friends do, and can be tapped the same.
		local mates: { [number]: boolean } = {}
		for _, m in (require(script.Parent.Parent.Squads) :: any).now().list or {} do
			mates[m.id], friendOf[m.id] = true, true
		end
		local function pingFor(p: Player): GuiObject
			local f = others[p]
			if f then
				return f
			end
			local friend = friendOf[p.UserId] == true
			-- (Someone in your squad has a blue ring, a friend a green one.)
			local mate = mates[p.UserId] == true
			if friend then
				local okName, shown = pcall(function()
					return p.DisplayName
				end)
				local who = if okName and shown then shown else p.Name
				-- Tap a friend to warp to them (server op "friend"). The button is bigger than
				-- the face so a thumb finds it on a phone; the face sits in its middle.
				local hit = Ui.new("TextButton", { Name = `Friend{p.UserId}`, Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(48, 48), BackgroundTransparency = 1, ZIndex = 7, Parent = area }) :: TextButton
				local face = Ui.new("Frame", { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = Ui.WHITE, ZIndex = 7, Parent = hit }, {
					Ui.round(),
					Ui.stroke(if mate then 4 else 3, Color3.fromHex(if mate then "#1e88e5" else "#2e9d4f")),
				})
				Ui.new("ImageLabel", { Name = "Face", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = `rbxthumb://type=AvatarHeadShot&id={p.UserId}&w=60&h=60`, ZIndex = 7, Parent = face }, { Ui.round() })
				Ui.text({ Name = "Name", Text = who, TextSize = 14, Stroke = 2, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -5), Size = UDim2.fromOffset(120, 16), ZIndex = 7, Parent = hit })
				-- A soft grow under the mouse.
				local grow = Ui.new("UIScale", { Scale = 1, Parent = face }) :: UIScale
				hit.MouseEnter:Connect(function()
					TweenService:Create(grow, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.15 }):Play()
				end)
				hit.MouseLeave:Connect(function()
					TweenService:Create(grow, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
				end)
				local id = p.UserId
				hit.Activated:Connect(function()
					go(`friend:{id}`, who)
				end)
				f = hit :: any
			else
				f = Ui.new("Frame", { Name = `Player{p.UserId}`, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = Color3.fromHex("#ff8f00"), ZIndex = 6, Parent = area }, {
					Ui.round(),
					Ui.stroke(2, Ui.WHITE),
				})
			end
			others[p] = f :: GuiObject
			return f :: GuiObject
		end
		-- While a friend is on the map: what tapping them does (under the small map; along the
		-- top of the big one).
		local hint
		if big then
			hint = Ui.text({ Name = "FriendHint", Text = FRIENDS, TextSize = 20, Stroke = 2, StrokeColor = Ui.LINE, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, FOUND_TOP), Size = UDim2.new(1, -32, 0, 26), ZIndex = 8, Visible = false, Parent = card })
		else
			hint = Ui.text({ Name = "FriendHint", Text = FRIENDS, TextSize = 20, TextScaled = true, Stroke = 2, StrokeColor = Ui.LINE, LayoutOrder = hintOrder, Size = UDim2.new(1, 0, 0, 30), Visible = false, Parent = list })
			Ui.new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 14, Parent = hint })
		end
		local function pings()
			local anyFriend = false
			for _, p in Players:GetPlayers() do
				if p == me then
					continue
				end
				local at = p:GetAttribute("MapAt")
				local f = others[p]
				-- (A friend found after their dot was drawn: drawn again as a friend.)
				if f and friendOf[p.UserId] and not string.find(f.Name, "^Friend") then
					f:Destroy()
					others[p] = nil
					f = nil
				end
				if typeof(at) == "Vector2" then
					-- (One player's ping going wrong never takes the map down with it.)
					local ok, ping = pcall(function()
						return f or pingFor(p)
					end)
					if ok and ping then
						ping.Position = mapPos(P, at.X, at.Y)
						ping.Visible = true
						anyFriend = anyFriend or friendOf[p.UserId] == true
					end
				elseif f then
					f.Visible = false
				end
			end
			for p, f in others do
				if p.Parent ~= Players then
					f:Destroy()
					others[p] = nil
				end
			end
			if friendly ~= anyFriend then
				friendly = anyFriend
				layout()
			end
			hint.Visible = anyFriend and not infoTop and not foundList
		end
		task.spawn(function()
			for _, p in Players:GetPlayers() do
				if p ~= me and friendOf[p.UserId] == nil then
					local ok, yes = pcall(function()
						return me:IsFriendsWith(p.UserId)
					end)
					friendOf[p.UserId] = ok and yes == true
				end
			end
		end)
		pings()
		-- You: a dot with a soft ring, following you while the map is open.
		-- (One holder for its pulse, its point and the dot itself, side by side, so the dot sits on
		-- top: a GUI's children draw over it.)
		local you = Ui.new("Frame", { Name = "You", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 1, ZIndex = 6, Parent = area })
		local ring = Ui.new("Frame", { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = Color3.fromHex("#2f6fd6"), BackgroundTransparency = 0.7, ZIndex = 6, Parent = you }, { Ui.round() })
		-- Its point: the way you're facing, on the map (a white-rimmed blue tip just ahead of the dot,
		-- in a full-size holder that turns about the dot's middle).
		local aim = Ui.new("Frame", { Name = "Aim", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 7, Parent = you })
		Ui.new("Frame", { Name = "Tip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -9), Size = UDim2.fromOffset(16, 16), Rotation = 45, BackgroundColor3 = Color3.fromHex("#2f6fd6"), BorderSizePixel = 0, ZIndex = 7, Parent = aim }, {
			Ui.stroke(2.5, Ui.WHITE),
		})
		Ui.new("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#2f6fd6"), ZIndex = 8, Parent = you }, {
			Ui.round(),
			Ui.stroke(3, Ui.WHITE),
		})
		local function follow()
			local at = myXZ()
			you.Visible = at ~= nil
			if at then
				you.Position = mapPos(P, at.X, at.Y)
			end
			local b, fx, fz = facing()
			aim.Visible = b ~= nil
			if b then
				local ax, ay = P.mapXY(fx, fz)
				aim.Rotation = math.deg(math.atan2(ax, ay))
			end
			steer()
		end
		follow()
		task.spawn(function()
			local t0 = os.clock()
			local lastPing = 0
			local before = t0
			while card.Parent do
				follow()
				local dt = math.min(os.clock() - before, 0.1)
				before = os.clock()
				if not dragging and glide.Magnitude > 20 then
					fx -= glide.X * dt / AW
					fy -= glide.Y * dt / AH
					glide *= math.exp(-6 * dt)
					place()
				end
				if os.clock() - lastPing > 0.5 then
					lastPing = os.clock()
					pings()
				end
				local f = ((os.clock() - t0) % 1.6) / 1.6
				ring.Size = UDim2.fromOffset(18 + 18 * f, 18 + 18 * f)
				ring.BackgroundTransparency = 0.55 + 0.45 * f
				task.wait()
			end
			for _, c in conns do
				c:Disconnect()
			end
		end)
	end

	-- The Places section: the map, a Go! row for each place, and the rumours.
	placesSection = function(list: Instance, nextOrder: () -> number, P: any)
		heading(list, nextOrder(), "🗺️ Places")
		-- The Explorer's Book (client/Panels/Book): every place, secret, quest, key and rare find,
		-- with its count (opened from here and with B: no HUD button of its own).
		local Book = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ExplorerBook")) :: any
		local got, total = Book.total(Book.decode(me:GetAttribute("Book")))
		row(list, nextOrder(), { name = "Explorer's Book", line = `{got} of {total} pages found`, icon = "📖", kind = "green", button = "Open", onGo = function()
			local picker = list:FindFirstAncestor("WarpPicker")
			if picker then
				picker:Destroy()
			end
			open = nil
			ctx.open("book")
		end })
		local mapOrder = nextOrder()
		worldMap(list, mapOrder, P, nextOrder(), {
			-- (Its 🔍 and its ❗ badges open the big map, there.)
			onExpand = function(sx: number, sy: number, z: number, land: string?, pick: any?)
				local picker = list:FindFirstAncestor("WarpPicker")
				if picker then
					picker:Destroy()
				end
				open = nil
				worldMapPanel({ sx = sx, sy = sy, zoom = z, region = land, pick = pick })
			end,
		})
		if #P.RUMOURS > 0 then
			heading(list, nextOrder(), "🤫 Rumours")
			for _, r in P.RUMOURS do
				local card = Ui.new("Frame", { Name = "Rumour", LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 64), BackgroundColor3 = Color3.fromHex("#f3edff"), Parent = list }, {
					Ui.corner(16),
					Ui.stroke(3, Color3.fromHex("#d1c4e9")),
				})
				Ui.text({ Text = r.icon, TextSize = 28, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0, 44, 1, 0), Parent = card })
				Ui.text({ Name = "Hint", Text = `"{r.text}"`, Body = true, Weight = "heavy", TextSize = 17, TextColor3 = Ui.INK, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(62, 6), Size = UDim2.new(1, -74, 1, -12), Parent = card })
			end
		end
	end

	-- Your home in the city: straight up in the lift. None yet: the HOMES menu, to rent one.
	local function hasHome(): boolean
		local ok, HomeView = pcall(function()
			return require(script.Parent.Parent:WaitForChild("HomeView")) :: any
		end)
		return ok and HomeView.mine() ~= nil
	end
	local function goMyHome()
		if not hasHome() then
			ctx.open("homes")
			return
		end
		local HomeFurnish = require(script.Parent.Parent:WaitForChild("HomeFurnish")) :: any
		task.spawn(function()
			if HomeFurnish.goHome() then
				ctx.setVisit(nil)
			end
		end)
	end
	-- The business you own, if any ("diner", "cafe" or "cart").
	local function myBusiness(): (string?, any)
		local ok, Biz = pcall(function()
			return require(script.Parent.Parent:WaitForChild("Business")) :: any
		end)
		if ok then
			for _, id in { "diner", "cafe", "cart" } do
				if Biz.mine().owned[id] then
					return id, Biz
				end
			end
		end
		return nil, nil
	end

	-- The picker: "Where to?"
	-- friendsOnly: just the towns and friends to visit (the map's Friends button); else every place
	-- too (a Warp pad's list).
	local function pick(friendsOnly: boolean?)
		if open and (not open.Parent or not (open :: any).Visible) then
			-- Closed some other way (a menu swap): start afresh.
			open:Destroy()
			open = nil
		end
		if open or busy or Picking.active() then
			return
		end
		local overlay: Instance
		local function close()
			if overlay and overlay.Parent then
				overlay:Destroy()
			end
			open = nil
		end
		local o, _sheet, body = Ui.panel(ctx.gui, if friendsOnly then "Friends" else "✨ Warp Pad", { width = 560, height = 640, onClose = close })
		overlay = o
		overlay.Name = "WarpPicker"
		open = overlay
		pcall(Sfx.menuOpen)
		local list = Ui.scroller({ Name = "List", Size = UDim2.fromScale(1, 1), Parent = body })
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8), Parent = list })
		Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
		local order = 0
		local function nextOrder(): number
			order += 1
			return order
		end
		if not friendsOnly then
			Ui.text({ Name = "Ask", Text = "Where to?", TextSize = 24, TextColor3 = Color3.fromHex("#5e35b1"), LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 30), Parent = list })
			local visiting = ctx.visiting
			local atHome = not visiting and not TownCamera.isWalking()
			row(list, nextOrder(), { name = "My Town", line = if visiting then "Back home" elseif not atHome then "Back to your town" else "You're home already", icon = "🏠", kind = "green", here = atHome, onGo = function()
				go("home", "your town")
			end })
			row(list, nextOrder(), { name = "Hub", line = "The fountain in the middle of the world", icon = "⛲", onGo = function()
				go("hub", "the hub")
			end })
			row(list, nextOrder(), { name = "Cartopia Raceway", line = "Free laps and the Grand Prix", icon = "🏁", onGo = function()
				go("raceway", "the Cartopia Raceway")
			end })
			row(list, nextOrder(), { name = "My Home", line = if hasHome() then "Your flat in the city" else "Rent a flat in the city", icon = "🏙️", kind = if hasHome() then "green" else nil, onGo = function()
				close()
				goMyHome()
			end })
			-- Your business (client/Business): on foot to its counter. None yet: the BUSINESSES menu.
			local bizKind, Biz = myBusiness()
			row(list, nextOrder(), { name = if bizKind then "My Business" else "Run a Business", line = if bizKind then "Open a shift and serve customers" else "Lease a hot dog cart, a cafe or a diner", icon = if bizKind == "diner" then "🍔" elseif bizKind == "cafe" then "☕" else "🌭", kind = if bizKind then "green" else nil, onGo = function()
				close()
				if bizKind then
					task.spawn(Biz.go, bizKind)
				else
					ctx.open("business")
				end
			end })
			-- The cities, once you've found them by road (the server keeps the list: FoundPlaces).
			local P = places()
			if P then
				for _, p in P.LIST do
					if p.warp and found(p.id) then
						row(list, nextOrder(), { name = p.name, line = p.sub, icon = p.icon, onGo = function()
							go(`place:{p.id}`, p.name)
						end })
					end
				end
				-- The secrets they've been inside: back to the way in, on foot.
				for _, sec in P.SECRETS or {} do
					if found(sec.id) then
						row(list, nextOrder(), { name = sec.name, line = sec.sub, icon = sec.icon, onGo = function()
							go(`secret:{sec.id}`, sec.name)
						end })
					end
				end
				placesSection(list, nextOrder, P)
			end
		end
		local loading = Ui.text({ Name = "Loading", Text = "…", TextSize = 32, TextColor3 = Ui.INK, LayoutOrder = 50, Size = UDim2.new(1, 0, 0, 40), Parent = list })
		task.spawn(function()
			local okHere, here = Remote.social("players", nil, true)
			local friends = friendsAway()
			if not overlay.Parent then
				return
			end
			loading:Destroy()
			local towns: { any } = if okHere and type(here) == "table" then here else {}
			-- A surprise: any town in this server, or a friend's.
			local choices: { any } = {}
			for _, p in towns do
				table.insert(choices, { id = p.id, name = p.townName or p.name })
			end
			for i, f in friends do
				if i > 10 then
					break
				end
				table.insert(choices, { id = f.id, name = `{f.name}'s town` })
			end
			if #choices > 0 then
				row(list, nextOrder(), { name = "Surprise me!", line = "Any town, picked at random", icon = "🎲", onGo = function()
					local c = choices[math.random(1, #choices)]
					go(c.id, c.name)
				end })
			end
			heading(list, nextOrder(), "🚗 In this server")
			if #towns == 0 then
				Ui.text({ Name = "Note", Text = "Nobody else here yet", TextSize = 20, TextColor3 = Color3.fromHex("#37506a"), TextWrapped = true, LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 40), Parent = list })
			end
			for _, p in towns do
				row(list, nextOrder(), { name = p.townName or p.name, line = `{p.name}   ⭐ {p.level}   🏆 {p.trophies}`, userId = p.id, onGo = function()
					go(p.id, p.townName or p.name)
				end })
			end
			if #friends > 0 then
				heading(list, nextOrder(), "👫 Friends everywhere")
				for i, f in friends do
					if i > MAX_FRIENDS then
						break
					end
					local line = if f.cartopia then "🟢 Playing Cartopia, their town as last saved" elseif f.online then "🟢 Online, their town as last saved" else "Offline, their town as last saved"
					row(list, nextOrder(), { name = f.name, line = line, userId = f.id, onGo = function()
						go(f.id, `{f.name}'s town`)
					end })
				end
			end
		end)
	end

	-- The world map: the HUD's MAP button, and M anywhere outside Velora (whose own map M opens
	-- there). The same map as the Warp pad's Places, pins and all, with a rail of big picture
	-- buttons down its left for the trips made most (Kegan's pick, 2026-12-28: "Build all five").
	worldMapPanel = function(focus: { [string]: any }?)
		if open and open.Parent then
			if open.Name == "WorldMap" then
				open:Destroy()
				open = nil
			end
			return
		end
		if busy or Picking.active() then
			return
		end
		local P = places()
		if not P then
			return
		end
		local overlay: Instance
		local function close()
			if overlay and overlay.Parent then
				overlay:Destroy()
			end
			open = nil
		end
		-- Big: most of the screen (Kegan, 2026-12-18: "expand the map to not make it as busy").
		local o, _sheet, body, extras = Ui.panel(ctx.gui, "🗺️ Map", { width = MAP_PANEL_W, height = MAP_PANEL_H, onClose = close })
		overlay = o
		overlay.Name = "WorldMap"
		open = overlay
		pcall(Sfx.menuOpen)
		local rail = Ui.new("Frame", { Name = "Rail", BackgroundTransparency = 1, Parent = body })
		local list = Ui.new("Frame", { Name = "List", BackgroundTransparency = 1, Parent = body })
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), Parent = list })
		-- (Its size before Roblox lays it out, as Ui.panel sizes the sheet: for the first frame and
		-- the previews.)
		local okAbs, hud = pcall(function()
			return ctx.gui.AbsoluteSize
		end)
		local sc = ctx.gui:FindFirstChildOfClass("UIScale") :: UIScale?
		local hw, hh = 0, 0
		if okAbs and hud then
			hw, hh = hud.X / (if sc then sc.Scale else 1), hud.Y / (if sc then sc.Scale else 1)
		end
		if hw < 1 then
			hw, hh = ctx.gui.Size.X.Offset, ctx.gui.Size.Y.Offset
		end
		local _, topInset = Ui.topbarInset()
		local size = Vector2.new(math.min(MAP_PANEL_W, hw - 200) - 28 - 4, math.min(MAP_PANEL_H, hh - 40 - topInset) - 85 - 4)
		-- The rail: one column, or two on a phone's low screen.
		do
			local short = hh > 0 and hh < 700
			type Stop = { id: string, label: string, pic: string, colors: { string }, key: string?, go: () -> () }
			local stops: { Stop } = {
				{ id = "town", label = "My Town", pic = "mytown", colors = { "#5cc0ff", "#1b63dc" }, go = function()
					go("home", "your town")
				end },
				{ id = "home", label = "My Home", pic = "home", colors = { "#8be85a", "#1f9a3c" }, go = function()
					close()
					goMyHome()
				end },
				{ id = "hub", label = "Hub", pic = "fountain", colors = { "#ffe05a", "#ff9a1a" }, go = function()
					go("hub", "the hub")
				end },
				{ id = "velora", label = "Velora", pic = "skyline", colors = { "#5fe6d6", "#0f8a8c" }, go = function()
					if found("meridian") then
						go("place:meridian", "Velora City")
					else
						ctx.toast("Drive to Velora once, then you can warp there")
					end
				end },
				{ id = "friends", label = "Friends", pic = "pals", colors = { "#ff93c6", "#dc2f7c" }, go = function()
					close()
					pick(true)
				end },
				{ id = "book", label = "Book", pic = "bookmark", colors = { "#b98aff", "#6230d2" }, key = "B", go = function()
					close()
					ctx.open("book")
				end },
			}
			local kind, Biz = myBusiness()
			if kind then
				table.insert(stops, 3, { id = "business", label = "My Shop", pic = "stall", colors = { "#ffb35c", "#f0541e" }, go = function()
					close()
					task.spawn(Biz.go, kind)
				end })
			end
			local cols = if short then 2 else 1
			local rows = math.ceil(#stops / cols)
			local RAIL_GAP = 14 -- (8 to see between their outlines, as between them and the map)
			local tw = if short then 112 else 128
			local railW = tw * cols + RAIL_GAP * (cols - 1)
			local th = (size.Y - RAIL_GAP * (rows - 1)) / rows - 5
			-- (Their tops and bottoms in line with the map's: a tile's face rides 5 up on its side.)
			rail.Position = UDim2.fromOffset(0, 9)
			rail.Size = UDim2.new(0, railW, 1, -4)
			list.Position = UDim2.fromOffset(railW + 10, 0)
			list.Size = UDim2.new(1, -railW - 10, 1, 0)
			size -= Vector2.new(railW + 10, 0)
			local text = if short then 19 else 21
			local pic = math.floor(math.clamp(th - text - 18, 34, 76))
			for i, st in stops do
				local c, r = (i - 1) % cols, (i - 1) // cols
				-- (An odd one out at the end takes the whole row.)
				local wide = i == #stops and c == 0 and cols == 2
				local _, face = PicTile.new({
					Name = st.id,
					Position = UDim2.new(0, c * (tw + RAIL_GAP), r / rows, r * RAIL_GAP / rows),
					Size = UDim2.new(0, if wide then railW else tw, 1 / rows, -RAIL_GAP * (rows - 1) / rows - 5),
					Parent = rail,
				}, { pic = st.pic, label = st.label, colors = st.colors, picSize = pic, textSize = text, width = if wide then railW else tw, radius = 16 }, st.go)
				if st.key and UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled then
					local cap = Ui.new("Frame", { Name = "KeyCap", Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = Ui.WHITE, ZIndex = 6, Parent = face }, { Ui.corner(6), Ui.stroke(2, Ui.LINE) })
					Ui.text({ Text = st.key, TextSize = 13, TextColor3 = Ui.INK, Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = cap })
				end
			end
		end
		local f = focus :: any
		-- The lands past the edges have a map each (shared/MapRegions): a tab for each one you've been to
		-- (or have a quest or a clue under way in), a dot on those with one. It opens on the one you're in.
		local Regions = regionsOf()
		local here = regionHere()
		local busyIn: { [string]: boolean } = {}
		for _, h in mapHints() do
			-- (A quest nobody's taken yet doesn't count: its ❗ is there when you go.)
			if h.icon == "🔍" or h.icon == "📜" then
				busyIn[h.region] = true
			end
		end
		local title = overlay:FindFirstChild("Title", true) :: TextLabel?
		local tabs: { [string]: GuiObject } = {}
		local canOpen: { [string]: boolean } = {}
		-- (The place they searched for, or the one they're being guided to.)
		local find: any? = GuideMe.spot()
		if find and string.sub(find.id, 1, #MapFind.PREFIX) ~= MapFind.PREFIX then
			find = nil
		end
		local showing = "main" -- the land whose map is up
		local show: (id: string, at: any?, pickIt: any?) -> ()
		show = function(id: string, at: any?, pickIt: any?)
			local old = list:FindFirstChild("WorldMap")
			if old then
				old:Destroy()
			end
			for k, t in tabs do
				local st = t:FindFirstChildOfClass("UIStroke")
				t.BackgroundColor3 = if k == id then Color3.fromHex("#ffd23f") else Ui.WHITE
				if st then
					st.Color = if k == id then Color3.fromHex("#7a4a00") else Ui.LINE
				end
			end
			if title then
				Ui.setText(title, if id == "main" then "🗺️ Map" else `{Regions.byId[id].icon} {Regions.byId[id].name}`)
			end
			showing = id
			worldMap(list, 1, P, nil, { big = true, size = size, focus = at, region = id, pick = pickIt, lands = canOpen, toLand = show, find = find })
		end
		local lands = {}
		for _, r in Regions.LIST do
			if r.id == "main" or r.id == here or busyIn[r.id] or found(r.place) then
				table.insert(lands, r)
				canOpen[r.id] = true
			end
		end
		if #lands > 1 then
			for i, r in lands do
				local t = Ui.new("TextButton", { Name = `Land{r.id}`, Text = "", AutoButtonColor = false, LayoutOrder = i, Size = UDim2.fromOffset(44, 40), BackgroundColor3 = Ui.WHITE, Parent = extras }, {
					Ui.corner(12),
					Ui.stroke(2.5, Ui.LINE),
				})
				t:SetAttribute("Tip", r.name)
				Ui.glyph(t, r.icon, 23)
				if busyIn[r.id] then
					Ui.new("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(13, 13), BackgroundColor3 = Color3.fromHex("#9575cd"), ZIndex = 3, Parent = t }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
				end
				tabs[r.id] = t
				Ui.onTap(t :: any, function()
					pcall(Sfx.tab)
					show(r.id)
				end)
			end
		end
		-- Goes to a place they searched for: all the way in on it, its pin and its card up.
		local function goFind(h: any)
			find = h
			local land = Regions.byId[h.region]
			local sx, sy = Regions.point(land, h.mx, h.mz)
			show(land.id, { sx = sx, sy = sy, zoom = land.zoom }, h)
		end
		-- The search's own menu, in the map's place: what's picked there opens the map on it, its X on
		-- what was showing.
		local function search(): any
			local at = showing
			close()
			return MapFind.open(ctx.gui, {
				onPick = function(e: any)
					worldMapPanel({ find = e })
				end,
				onBack = function()
					worldMapPanel({ region = at })
				end,
			})
		end
		MapFind.button(extras, 0, search)
		Warp._search = search
		if f and f.find then
			goFind(MapFind.spot(f.find, canOpen))
			return
		end
		show(if f and f.region then f.region else here, if f and f.zoom and f.zoom > 1 then f else nil, f and f.pick)
	end
	Warp.map = worldMapPanel
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or input.KeyCode ~= Enum.KeyCode.M then
			return
		end
		-- (Inside Velora, M is its own map's: client/Popups/CityMap.)
		local okCity, CityMapUi = pcall(require, script.Parent.CityMap)
		if okCity and CityMapUi.shown and (CityMapUi.shown() or os.clock() - (CityMapUi.lastKey or -1) < 0.2) then
			return
		end
		if open and open.Parent and open.Name ~= "WorldMap" then
			return
		end
		MapFind.close() -- (M's the map, always)
		-- (Mid-race a warp off the map would throw the race away: LEAVE RACE first, as B's book does.)
		if not open and (RaceLock.active() or me:GetAttribute("Racing") == true) then
			return
		end
		worldMapPanel()
	end)
	Warp.open = function()
		pick()
	end
	GuideMe.start(ctx.toast)
	GuidePill.start()
	Warp.go = function(to: string, name: string?): boolean
		if busy or Picking.active() then
			return false
		end
		task.spawn(go, to, name)
		return true
	end
	-- Taps on a pad open the picker (its ClickDetector).
	local wired: { [Instance]: boolean } = {}
	local function wire()
		for _, p in all do
			local click = p.model.PrimaryPart and p.model.PrimaryPart:FindFirstChildOfClass("ClickDetector")
			if click and not wired[click] then
				wired[click] = true
				click.MouseClick:Connect(function()
					pick()
				end)
			end
		end
	end
	wire()

	local last = 0
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		if #all == 0 then
			if t - last >= 0.2 then
				last = t
				lookAgain(t)
			end
			return
		end
		-- The pads near the camera come alive.
		local cam = workspace.CurrentCamera
		local eye = if cam then cam.CFrame.Position else Vector3.zero
		for _, p in all do
			local away = (p.at - eye).Magnitude
			if p.sign then
				local far = away > LABEL_FROM
				if p.sign.Enabled ~= far then
					p.sign.Enabled = far
				end
			end
			if away > ANIMATE or not p.model.Parent then
				continue
			end
			-- (A slow breath, one pair of chevrons after the other.)
			for _, arrow in p.arrows do
				local k = if string.byte(arrow.Name, 6) % 2 == 0 then math.pi else 0
				arrow.Transparency = 0.22 + 0.2 * math.sin(t * 2.2 + k)
			end
		end
		-- Five times a second: are they standing (or driving) on a pad?
		if t - last < 0.2 then
			return
		end
		last = t
		lookAgain(t)
		wire()
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local pos = root.Position
		local nearest: Pad? = nil
		local nearestD = math.huge
		for _, p in all do
			local d = Vector2.new(pos.X - p.at.X, pos.Z - p.at.Z).Magnitude
			if d < nearestD then
				nearest, nearestD = p, d
			end
		end
		if onPad and (not nearest or nearest.model ~= onPad or nearestD > LEAVE) then
			onPad = nil
		end
		if nearest and nearestD <= RADIUS and math.abs(pos.Y - nearest.at.Y) < 20 and not onPad then
			onPad = nearest.model
			if t >= quietUntil then
				pick()
			end
		end
	end)
end

return Warp
