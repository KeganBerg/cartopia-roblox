--!strict
-- Warp pads (server/World.warpPad): one at the front of every town. Step or drive onto one, tap it,
-- or tap the HUD's 🌀 WARP button, and a picker asks "Where to?": your own town, your town square
-- or the hub plaza on foot (Roblox's own walking), a surprise, the
-- towns of everyone in this server, then your Roblox friends' towns wherever they are (offline or
-- on another server they show as last saved, server/AwayTowns). Picking one warps you there: the
-- screen swirls into spinning rainbow colour, you land at their town's gate, and it clears again.
--
-- Its Places section (shared/Places) shows the world map, turned so Meridian City is on the right,
-- with a pin on each place out past the towns and a dot where you are: tap a pin or its Go! row and
-- you're driving in on the road there. Secrets get no pin, only a rumour or two to go on.
-- Friends in this server show on it as their headshot: tap one to warp to them (server op "friend").
--
-- This also brings the pads to life near you: the halos spin (each its own way and speed) and
-- bob, and the portal's colour drifts round the rainbow.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local TownCamera = require(script.Parent.Parent.TownCamera)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

local Warp = {}
-- Opens the "Where to?" picker (set once the HUD's button is built).
Warp.open = function() end
Warp.map = function() end
-- Warps straight somewhere ("hub", "place:<id>", ...; see travel below) with the swirl, as a Warp
-- menu row does (set once the HUD's button is built; Goals' Go uses it). false: not ready yet.
Warp.go = function(_to: string, _name: string?): boolean
	return false
end

local RADIUS = 16 -- how close to a pad's middle counts as on it (its disc is 18 across)
-- How far from a pad's middle to step before it can open again: just off its disc (it was 26, a
-- good few steps past the rim, so walking off and back on did nothing; Kegan, 2026-12-11).
local LEAVE = RADIUS + 3
local ANIMATE = 700 -- pads further than this from the camera keep still
local ROW_H = 80
local MAX_FRIENDS = 30
local MAP_ASPECT = 1.25 -- the world map card's width over its height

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

-- Whether this player has found a city (Meridian City, Downtown Highvale) by road, or been inside a
-- secret (the sewer, the ice cave): the server
-- keeps the list (server/Prefs) in the FoundPlaces attribute. Other places are always open.
local function found(id: string): boolean
	-- (Meridian Arena opens with Meridian.)
	if id == "arena" then
		id = "meridian"
	end
	if id ~= "meridian" and id ~= "highvale" and id ~= "sewer" and id ~= "icecave" and id ~= "cove" then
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

-- ---- The world map ---------------------------------------------------------------------------------
-- Turned so Meridian is on the right (shared/Places.mapXY): the towns' rings and the countryside on
-- the left, the farmland round them, Downtown Highvale at the farmland's corner and the highway on
-- out to Meridian City.
local MAP_EXT_X = 23400 -- studs across the card (Meridian and its outskirts whole at the right)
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

type Pad = { model: Model, at: Vector3, halos: { { model: Model, base: CFrame, speed: number, phase: number } }, portal: BasePart? }

-- The pads in the world, keeping the entries in `have` (a halo's resting pivot is read once, before
-- it starts to spin) and adding any that have arrived since.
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
			local pad: Pad = { model = m, at = m.PrimaryPart.Position, halos = {}, portal = m:FindFirstChild("Portal") :: BasePart? }
			for h = 1, 3 do
				local halo = m:FindFirstChild(`Halo{h}`)
				if halo and halo:IsA("Model") then
					table.insert(pad.halos, { model = halo, base = halo:GetPivot(), speed = (if h % 2 == 0 then -1 else 1) * (0.6 + h * 0.35), phase = h * 1.7 })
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
			if not seen[f.Id] and not Players:GetPlayerByUserId(f.Id) then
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
			end
		elseif to == "raceway" then
			-- Driven there: the server puts them in their car in the raceway's pit lane.
			local cartopia = game:GetService("ReplicatedStorage"):FindFirstChild("Cartopia")
			local r = cartopia and cartopia:FindFirstChild("Raceway")
			ok = r ~= nil and r:IsA("RemoteEvent")
			if ok then
				(r :: RemoteEvent):FireServer("travel")
				ctx.setVisit(nil)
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

	local function row(list: Instance, order: number, o: { name: string, line: string, userId: number?, icon: string?, onGo: () -> (), kind: string? })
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
		Ui.buy({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, -1), Size = UDim2.fromOffset(112, 50), Parent = r }, "Go!", o.kind or "garage", o.onGo, 22)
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
	-- The world map: the land, the roads, a pin on each place out past the towns (tap one to go)
	-- and a dot where you are, kept up to date while the map is open.
	local function worldMap(list: Instance, order: number, P: any, hintOrder: number)
		-- A set height (in the HUD's units, so a phone sees the same map, smaller), the map in the
		-- middle at one scale both ways.
		local mapH = 380
		local card = Ui.new("Frame", { Name = "WorldMap", LayoutOrder = order, Size = UDim2.new(1, 0, 0, mapH), BackgroundColor3 = Color3.fromHex("#e3eed6"), BorderSizePixel = 0, ClipsDescendants = true, Parent = list }, {
			Ui.corner(18),
			Ui.stroke(3, Color3.fromHex("#b39ddb")),
		})
		Ui.new("UIGradient", { Rotation = 90, Color = Ui.seq("#eaf3de", "#d6e6c6"), Parent = card })
		local area = Ui.new("Frame", { Name = "Area", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(math.floor(mapH * MAP_ASPECT), mapH), BackgroundTransparency = 1, Parent = card })
		-- The land: the picture baked from the world itself (tools/worldmap: hills, the lake, the
		-- forests tree by tree, the fields, farmsteads, cliffs, every road, the towns, Meridian's
		-- buildings and the Raceway), once it's uploaded; until then a plain drawing of it.
		local art = worldMapArt()
		if art then
			local img = Ui.new("ImageLabel", { Name = "Land", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Stretch, Parent = area })
			img:SetAttribute("Key", "worldmap:map")
			pcall(function()
				local Pictures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pictures")) :: any
				Pictures.set(img, "Image", art.id)
			end)
		else
			local L = P.landscape()
			-- The land: the cliffs round the world's edge, the farmland inside them, the mountains'
			-- band, then the towns' plain. (The cliffs' foot is about 400 in from the edge: the camps
			-- stand at it, so their pins sit right by the grey.)
			worldRect(P, area, "Cliffs", 0, 0, L.REACH * 2, L.REACH * 2, "#a8a29a", 0.04)
			worldRect(P, area, "Farmland", 0, 0, (L.REACH - 400) * 2, (L.REACH - 400) * 2, "#cfe2a2", 0.03)
			worldRect(P, area, "Country", 0, 0, L.COUNTRY * 2, L.COUNTRY * 2, "#93c27f", 0.06)
			worldRect(P, area, "Towns", 0, 0, L.INNER * 2, L.INNER * 2, "#bfe2a9", 0.02)
			-- The ring roads, the Country Loop and the Farm Loop.
			for r = 0, L.RINGS do
				local h = (r + 0.5) * L.PITCH
				local ring = worldRect(P, area, "Ring", 0, 0, h * 2, h * 2, nil, 0.02)
				Ui.stroke(2, Color3.new(1, 1, 1), 0.15).Parent = ring
			end
			for _, loop in { { L.BRIDGE.x, 560 }, { L.FARM_LOOP, 900 } } do
				local f = worldRect(P, area, "Loop", 0, 0, loop[1] * 2, loop[1] * 2, nil, loop[2] / (loop[1] * 2))
				Ui.stroke(2, Color3.fromHex("#fff8e6"), 0.05).Parent = f
			end
			-- The roads out to them (ring road -> Country Loop -> gorge -> Farm Loop).
			for k, road in L.ROADS do
				if (k >= 2 and k <= 5) or (k > L.FARM_ROAD and k <= L.FARM_ROAD + 4) then
					local a, b = road[1], road[#road]
					mapLine(P, area, a[1], a[2], b[1], b[2], 2, "#fff8e6", 0.05)
				end
			end
			-- Downtown Highvale: its square of blocks, streets between.
			local lines = L.CITY_LINES
			local lo, hi = math.min(lines[1], lines[#lines]), math.max(lines[1], lines[#lines])
			local hv = worldRect(P, area, "Highvale", (lo + hi) / 2, (lo + hi) / 2, hi - lo + 60, hi - lo + 60, "#a7b4c2", 0.08)
			for _, line in lines do
				local f = (line - lo + 30) / (hi - lo + 60)
				Ui.new("Frame", { Name = "St", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(f, 0.5), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.25, BorderSizePixel = 0, Parent = hv })
				Ui.new("Frame", { Name = "St", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, f), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.25, BorderSizePixel = 0, Parent = hv })
			end
			-- The highway up to Meridian, and the city: its blocks with streets between (u, v lie
			-- square to the map: u across, v up).
			local M = P.metro()
			local hx0, hz0 = M.toWorld(0, M.HIGHWAY_FROM)
			local hx1, hz1 = M.toWorld(0, M.V0)
			mapLine(P, area, lo, lo, hx0, hz0, 3, "#6b7785")
			mapLine(P, area, hx0, hz0, hx1, hz1, 3, "#6b7785")
			local cx, cz = M.toWorld((M.U0 + M.U1) / 2, (M.V0 + M.V1) / 2)
			local city = Ui.new("Frame", {
				Name = "Meridian",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = mapPos(P, cx, cz),
				Size = UDim2.fromScale((M.V1 - M.V0 + 80) / MAP_EXT_X, (M.U1 - M.U0 + 80) / MAP_EXT_Y),
				BackgroundColor3 = Color3.fromHex("#98a6b6"),
				BorderSizePixel = 0,
				Parent = area,
			}, { Ui.new("UICorner", { CornerRadius = UDim.new(0.06, 0) }) })
			-- (u runs up the map, v to the right.)
			for _, u in M.U_LINES do
				Ui.new("Frame", { Name = "St", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 1 - (u - M.U0 + 40) / (M.U1 - M.U0 + 80)), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.3, BorderSizePixel = 0, Parent = city })
			end
			for _, v in M.V_LINES do
				Ui.new("Frame", { Name = "St", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale((v - M.V0 + 40) / (M.V1 - M.V0 + 80), 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.3, BorderSizePixel = 0, Parent = city })
			end
		end

		-- The pins: the hub, then each place. Tap to go.
		-- below: the name under the spot (where pins stand close); align: which way the name runs
		-- from the pin (nil: kept inside the card at the map's edges).
		local placed: { { holder: GuiObject, label: TextLabel, text: string } } = {}
		local function pin(name: string, icon: string, x: number, z: number, label: string, onGo: () -> ())
			local holder = Ui.new("TextButton", {
				Name = `Pin{name}`,
				Text = "",
				AutoButtonColor = false,
				AnchorPoint = Vector2.new(0.5, 1),
				Position = mapPos(P, x, z),
				Size = UDim2.fromOffset(40, 46),
				BackgroundTransparency = 1,
				ZIndex = 5,
				Parent = area,
			})
			local disc = Ui.new("Frame", { Name = "Disc", Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Ui.WHITE, ZIndex = 5, Parent = holder }, {
				Ui.round(),
				Ui.stroke(3, Color3.fromHex("#5e35b1")),
			})
			Ui.text({ Name = "Icon", Text = icon, TextSize = 24, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = disc })
			-- The point under the disc, down to the spot.
			local tip = Ui.new("Frame", { Name = "Tip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(20, 40), Size = UDim2.fromOffset(10, 10), Rotation = 45, BackgroundColor3 = Color3.fromHex("#5e35b1"), BorderSizePixel = 0, ZIndex = 4, Parent = holder })
			local _ = tip
			-- Its name (placed by placeLabels below, clear of the other pins and names).
			local text = Ui.text({ Name = "Label", Text = label, TextSize = 18, Stroke = 2, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0, 20, 0, -21), Size = UDim2.fromOffset(190, 21), ZIndex = 6, Parent = holder })
			table.insert(placed, { holder = holder, label = text, text = label })
			holder.Activated:Connect(onGo)
			return holder
		end
		pin("Hub", "⛲", 0, 0, "Hub", function()
			go("hub", "the hub")
		end)
		for _, p in P.LIST do
			if p.pin then
				pin(p.id, p.icon, p.x, p.z, p.name, function()
					if p.id == "raceway" then
						go("raceway", "the Cartopia Raceway")
					elseif not found(p.id) then
						-- A city warps you only once you've driven there.
						ctx.toast(`{p.icon} Drive to {p.name} once to warp there`)
					else
						go(`place:{p.id}`, p.name)
					end
				end)
			end
		end
		-- No pin over another, and no name over a pin or another name (Kegan's rule: no overlaps,
		-- ever). Pins that stand closer than a disc (the Raceway, the Half Mile and Meridian all sit
		-- in the city) are eased apart; then each name, in order, takes the first side of its pin
		-- (over, under, right, left) that's clear and inside the map, else the least crowded one.
		do
			local AW, AH = area.Size.X.Offset, area.Size.Y.Offset
			local spots: { Vector2 } = {}
			for i, e in placed do
				spots[i] = Vector2.new(e.holder.Position.X.Scale * AW, e.holder.Position.Y.Scale * AH)
			end
			local GAP = 46
			for _ = 1, 30 do
				local moved = false
				for i = 1, #spots do
					for j = i + 1, #spots do
						local d = spots[j] - spots[i]
						if d.Magnitude < GAP then
							local push = (if d.Magnitude > 0.01 then d.Unit else Vector2.new(1, 0)) * (GAP - d.Magnitude) / 2
							spots[i] -= push
							spots[j] += push
							moved = true
						end
					end
				end
				if not moved then
					break
				end
			end
			-- Each disc's box, in the map's own units (a pin stands with its tip on its spot).
			local function discBox(i: number): Rect
				local s = spots[i]
				return Rect.new(s.X - 20, s.Y - 46, s.X + 20, s.Y - 6)
			end
			local function overlap(a: Rect, b: Rect): number
				local w = math.min(a.Max.X, b.Max.X) - math.max(a.Min.X, b.Min.X)
				local h = math.min(a.Max.Y, b.Max.Y) - math.max(a.Min.Y, b.Min.Y)
				return if w > 0 and h > 0 then w * h else 0
			end
			local boxes: { Rect } = {}
			for i = 1, #placed do
				boxes[i] = discBox(i)
			end
			local TextService = game:GetService("TextService")
			-- The most crowded pins name themselves first, while there's room round them.
			local order = {}
			local crowd = {}
			for i = 1, #placed do
				table.insert(order, i)
				crowd[i] = 0
				for j = 1, #placed do
					if j ~= i and (spots[j] - spots[i]).Magnitude < 130 then
						crowd[i] += 1
					end
				end
			end
			table.sort(order, function(a, b)
				if crowd[a] ~= crowd[b] then
					return crowd[a] > crowd[b]
				end
				return a < b
			end)
			for _, i in order do
				local e = placed[i]
				local s = spots[i]
				e.holder.Position = UDim2.new(0, s.X, 0, s.Y)
				local okW, size = pcall(function()
					return TextService:GetTextSize(e.text, 18, Enum.Font.LuckiestGuy, Vector2.new(400, 40))
				end)
				local w = math.max(if okW and size then size.X else 0, #e.text * 11) + 8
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
					{ "over", s.X - w / 2, s.Y - 90 },
					{ "under", s.X - w / 2, s.Y + 24 },
				}
				-- (A name over or under its pin slides along to stay inside the map.)
				for _, side in sides do
					if side[1] == "over" or side[1] == "under" then
						side[2] = math.clamp(side[2], 0, math.max(0, AW - w))
					end
				end
				local best, bestScore = sides[1], math.huge
				for _, side in sides do
					local r = Rect.new(side[2], side[3], side[2] + w, side[3] + 21)
					local score = 0
					for j, b in boxes do
						if j ~= i then
							-- (Over a pin is worse than over another name.)
							score += overlap(r, b) * (if j <= #placed then 3 else 1)
						end
					end
					-- A name further from its pin only when nearer ones are taken.
					if math.abs(side[3] - (s.Y - 37)) > 40 then
						score += 1
					end
					-- Outside the map: as bad as a crowded side.
					local outX = math.max(0, -r.Min.X) + math.max(0, r.Max.X - AW)
					local outY = math.max(0, -r.Min.Y) + math.max(0, r.Max.Y - AH)
					score += (outX + outY) * 40
					if score < bestScore - 0.5 then
						best, bestScore = side, score
					end
				end
				table.insert(boxes, Rect.new(best[2], best[3], best[2] + w, best[3] + 21))
				-- (The holder's top-left is the disc's: (s.X - 20, s.Y - 46).)
				e.label.AnchorPoint = Vector2.new(0, 0)
				e.label.Size = UDim2.fromOffset(w, 21)
				e.label.Position = UDim2.fromOffset(best[2] - (s.X - 20), best[3] - (s.Y - 46))
				e.label.TextXAlignment = if best[1] == "right" then Enum.TextXAlignment.Left elseif best[1] == "left" then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
			end
		end
		-- The Side Quests (shared/SideQuests): a ❗ at each giver with a quest to give or finish, a 📜
		-- where a quest under way wants you next. Tap one for who, what and where. (Secret ones
		-- have no pins: they're found by their clues.)
		pcall(function()
			local Quests = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SideQuests")) :: any
			-- Where on the card (pixels in the map's area) the place pins' discs and names are, so
			-- a quest's dot never sits on one: it's nudged round until it's clear.
			local AW, AH = math.floor(mapH * MAP_ASPECT), mapH
			local busy: { { number } } = {}
			local function px(x: number, z: number): (number, number)
				local at = mapPos(P, x, z)
				return at.X.Scale * AW, at.Y.Scale * AH
			end
			-- (Each place pin's disc and name, where the layout above put them.)
			for _, e in placed do
				local hx, hy = e.holder.Position.X.Offset, e.holder.Position.Y.Offset
				table.insert(busy, { hx - 22, hy - 48, hx + 22, hy })
				local lx, ly = hx - 20 + e.label.Position.X.Offset, hy - 46 + e.label.Position.Y.Offset
				table.insert(busy, { lx, ly, lx + e.label.Size.X.Offset, ly + e.label.Size.Y.Offset })
			end
			-- (The compass, in the card's bottom-left corner.)
			table.insert(busy, { -60, AH - 120, 120, AH + 60 })
			local R = 18
			local function free(cx: number, cy: number): boolean
				if cx < R or cy < R or cx > AW - R or cy > AH - R then
					return false
				end
				for _, b in busy do
					if cx + R > b[1] and cx - R < b[3] and cy + R > b[2] and cy - R < b[4] then
						return false
					end
				end
				return true
			end
			local function nudge(cx: number, cy: number): (number?, number?)
				if free(cx, cy) then
					return cx, cy
				end
				for r = 8, 120, 6 do
					for k = 0, 15 do
						local a = k / 16 * math.pi * 2
						local nx, ny = cx + math.cos(a) * r, cy + math.sin(a) * r
						if free(nx, ny) then
							return nx, ny
						end
					end
				end
				return nil
			end
			local progress = Quests.decode(Players.LocalPlayer:GetAttribute("SideQuests") :: string?)
			for _, q in Quests.LIST do
				if q.secret or not q.giver then
					continue
				end
				local step = progress[q.id] or 0
				if step >= Quests.DONE then
					continue
				end
				local icon, x, z, words
				if step == 0 or step > #q.steps then
					icon, x, z = "❗", q.giver.x, q.giver.z
					words = if step == 0 then `❗ {q.giver.name} has a Side Quest: {q.name}` else `📜 {q.name}: head back to {q.giver.name}`
				else
					local s = q.steps[step]
					icon, x, z = "📜", s.x, s.z
					words = `📜 {q.name}: {s.text}`
				end
				local cx, cy = nudge(px(x, z))
				if not cx then
					continue
				end
				table.insert(busy, { cx - R, cy - R, cx + R, cy + R })
				local holder = Ui.new("TextButton", {
					Name = `Quest{q.id}`,
					Text = "",
					AutoButtonColor = false,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(cx, cy),
					Size = UDim2.fromOffset(28, 28),
					BackgroundColor3 = Color3.fromHex(if icon == "❗" then "#ffd23f" else "#fff8e1"),
					ZIndex = 4,
					Parent = area,
				}, {
					Ui.round(),
					Ui.stroke(2.5, Color3.fromHex("#7a4a00")),
				})
				Ui.text({ Name = "Icon", Text = icon, TextSize = 16, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = holder })
				holder.Activated:Connect(function()
					Sfx.click()
					ctx.toast(words)
				end)
			end
		end)
		-- The compass, in the card's bottom-left corner (out past the world's edge, clear of the land): the map is turned (Meridian to the right), so N, E, S
		-- and W sit where those ways really point. North is the world's -z (the mountain pass
		-- side, the Ironcrag rangers' cliffs), east +x (the lake and Eagle Rock).
		do
			local R = 46 -- the rose's radius
			local rose = Ui.new("Frame", { Name = "Compass", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10), Size = UDim2.fromOffset(R * 2, R * 2), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.05, ZIndex = 8, Parent = card }, {
				Ui.round(),
				Ui.stroke(3, Color3.fromHex("#5e35b1")),
			})
			-- Where each way points on the card: clockwise from straight up, in degrees.
			local function angle(wx: number, wz: number): number
				local ax, ay = P.mapXY(wx, wz)
				return math.deg(math.atan2(ax, ay))
			end
			local north = angle(0, -1000)
			-- The needle: red to the north, white to the south, a pin in the middle.
			for _, half in { { north, "#e53935", "NeedleN" }, { north + 180, "#f5f5f5", "NeedleS" } } do
				-- (A GUI turns about its own middle: the half sits in a full-size holder that turns.)
				local turn = Ui.new("Frame", { Name = half[3], AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Rotation = half[1], BackgroundTransparency = 1, ZIndex = 9, Parent = rose })
				Ui.new("Frame", { Name = "Half", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(9, R - 24), BackgroundColor3 = Color3.fromHex(half[2]), BorderSizePixel = 0, ZIndex = 9, Parent = turn }, {
					Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
					Ui.stroke(1.5, Color3.fromHex("#37474f")),
				})
			end
			Ui.new("Frame", { Name = "Pin", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = Color3.fromHex("#5e35b1"), ZIndex = 10, Parent = rose }, { Ui.round() })
			-- The four letters round the edge, upright, where those ways really are (N, E, S, W go
			-- round clockwise as on any compass; the map is only turned).
			for _, d in { { "N", 0, -1000 }, { "E", 1000, 0 }, { "S", 0, 1000 }, { "W", -1000, 0 } } do
				local r = math.rad(angle(d[2], d[3]))
				local isN = d[1] == "N"
				Ui.text({ Name = d[1], Text = d[1], TextSize = if isN then 22 else 18, TextColor3 = Color3.fromHex(if isN then "#e53935" else "#37474f"), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.sin(r) * (R - 12), 0.5, -math.cos(r) * (R - 12)), Size = UDim2.fromOffset(22, 22), ZIndex = 10, Parent = rose })
			end
		end
		-- The others in this server: friends as their headshot in a green ring with their name,
		-- everyone else a small orange dot (where they are comes from the server: MapAt, as far
		-- players aren't streamed in). Kept up to date while the map is open.
		local others: { [Player]: GuiObject } = {}
		local friendOf: { [number]: boolean } = {}
		local function pingFor(p: Player): GuiObject
			local f = others[p]
			if f then
				return f
			end
			local friend = friendOf[p.UserId] == true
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
					Ui.stroke(3, Color3.fromHex("#2e9d4f")),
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
		-- Under the map while a friend is on it: what tapping them does.
		local hint = Ui.text({ Name = "FriendHint", Text = "👫 Tap a friend on the map to warp to them!", TextSize = 20, TextScaled = true, Stroke = 2, StrokeColor = Ui.LINE, LayoutOrder = hintOrder, Size = UDim2.new(1, 0, 0, 30), Visible = false, Parent = list })
		Ui.new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 14, Parent = hint })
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
			hint.Visible = anyFriend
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
		local you = Ui.new("Frame", { Name = "You", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.fromHex("#2f6fd6"), ZIndex = 7, Parent = area }, {
			Ui.round(),
			Ui.stroke(3, Ui.WHITE),
		})
		local ring = Ui.new("Frame", { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = Color3.fromHex("#2f6fd6"), BackgroundTransparency = 0.7, ZIndex = 6, Parent = you }, { Ui.round() })
		local function follow()
			local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			you.Visible = root ~= nil
			if root then
				local at = root.CFrame.Position
				you.Position = mapPos(P, at.X, at.Z)
			end
		end
		follow()
		task.spawn(function()
			local t0 = os.clock()
			local lastPing = 0
			while card.Parent do
				follow()
				if os.clock() - lastPing > 0.5 then
					lastPing = os.clock()
					pings()
				end
				local f = ((os.clock() - t0) % 1.6) / 1.6
				ring.Size = UDim2.fromOffset(18 + 18 * f, 18 + 18 * f)
				ring.BackgroundTransparency = 0.55 + 0.45 * f
				task.wait(1 / 30)
			end
		end)
	end

	-- The Places section: the map, a Go! row for each place, and the rumours.
	placesSection = function(list: Instance, nextOrder: () -> number, P: any)
		heading(list, nextOrder(), "🗺️ Places")
		worldMap(list, nextOrder(), P, nextOrder())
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

	-- The picker: "Where to?"
	local function pick()
		if open and (not open.Parent or not (open :: any).Visible) then
			-- Closed some other way (a menu swap): start afresh.
			open:Destroy()
			open = nil
		end
		if open or busy or me:GetAttribute("NeedsPlot") == true then
			return
		end
		local overlay: Instance
		local function close()
			if overlay and overlay.Parent then
				overlay:Destroy()
			end
			open = nil
		end
		local o, _sheet, body = Ui.panel(ctx.gui, "✨ Warp Pad", { width = 560, height = 640, onClose = close })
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
		Ui.text({ Name = "Ask", Text = "Where to?", TextSize = 24, TextColor3 = Color3.fromHex("#5e35b1"), LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 30), Parent = list })
		local visiting = ctx.visiting
		row(list, nextOrder(), { name = "My Town", line = if visiting then "Back home" else "You're home already", icon = "🏠", kind = "green", onGo = function()
			go("home", "your town")
		end })
		row(list, nextOrder(), { name = "Hub", line = "The fountain in the middle of the world", icon = "⛲", onGo = function()
			go("hub", "the hub")
		end })
		row(list, nextOrder(), { name = "Cartopia Raceway", line = "Free laps and the Grand Prix", icon = "🏁", onGo = function()
			go("raceway", "the Cartopia Raceway")
		end })
		-- Your home in the city (shared/Homes): the lift takes you straight there. No home yet: the
		-- HOMES menu, to rent one.
		local homeOk, HomeView = pcall(function()
			return require(script.Parent.Parent:WaitForChild("HomeView")) :: any
		end)
		local hasHome = homeOk and HomeView.mine() ~= nil
		row(list, nextOrder(), { name = "My Home", line = if hasHome then "Your flat in the city" else "Rent a flat in the city", icon = "🏙️", kind = if hasHome then "green" else nil, onGo = function()
			close()
			if hasHome then
				local HomeFurnish = require(script.Parent.Parent:WaitForChild("HomeFurnish")) :: any
				task.spawn(function()
					if HomeFurnish.goHome() then
						ctx.setVisit(nil)
					end
				end)
			else
				ctx.open("homes")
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
				row(list, nextOrder(), { name = p.townName or p.name, line = `{p.name} · Lvl {p.level} · 🏆 {p.trophies}`, userId = p.id, onGo = function()
					go(p.id, p.townName or p.name)
				end })
			end
			if #friends > 0 then
				heading(list, nextOrder(), "👫 Friends everywhere")
				for i, f in friends do
					if i > MAX_FRIENDS then
						break
					end
					local line = if f.cartopia then "🟢 Playing Cartopia · their town as last saved" elseif f.online then "🟢 Online · their town as last saved" else "Offline · their town as last saved"
					row(list, nextOrder(), { name = f.name, line = line, userId = f.id, onGo = function()
						go(f.id, `{f.name}'s town`)
					end })
				end
			end
		end)
	end

	-- The HUD's 🌀 WARP button, over the free camera button in the right-hand column.
	-- (Same tile as the rest of the column, no words under it: a held tap or hover names it.)
	local tile = ctx.tile or 56
	local holder = Ui.new("Frame", { Name = "Warp", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -22, 1, -410), Size = UDim2.fromOffset(60, tile + 5), BackgroundTransparency = 1, Parent = ctx.gui })
	local _, face = Ui.button({ Name = "WarpButton", Position = UDim2.fromOffset(2, 0), Size = UDim2.fromOffset(tile, tile), Parent = holder }, "friends", pick, { radius = 16, stroke = 3, drop = 5, soft = 4, dark = 0.3, gloss = 0.6 })
	local spin = Ui.emojiIcon({ Name = "Icon", Text = "🌀", TextSize = 32, Size = UDim2.fromScale(1, 1), Parent = face }, 3)
	face:SetAttribute("Tip", "Warp")
	-- (What the "warp" tip pulses, client/Popups/Tips; its Show me opens the picker.)
	face:SetAttribute("Tut", "warp")
	-- The world map on its own (M anywhere outside Meridian, whose own map M opens there): the
	-- same map as the Warp menu's Places, pins and all.
	local function worldMapPanel()
		if open and open.Parent then
			if open.Name == "WorldMap" then
				open:Destroy()
				open = nil
			end
			return
		end
		if busy or me:GetAttribute("NeedsPlot") == true then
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
		local o, _sheet, body = Ui.panel(ctx.gui, "🗺️ Map", { width = 560, height = 470, onClose = close })
		overlay = o
		overlay.Name = "WorldMap"
		open = overlay
		pcall(Sfx.menuOpen)
		local list = Ui.new("Frame", { Name = "List", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = body })
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), Parent = list })
		Ui.new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
		worldMap(list, 1, P)
	end
	Warp.map = worldMapPanel
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or input.KeyCode ~= Enum.KeyCode.M then
			return
		end
		-- (Inside Meridian, M is its own map's: client/Popups/CityMap.)
		local okCity, CityMapUi = pcall(require, script.Parent.CityMap)
		if okCity and CityMapUi.shown and (CityMapUi.shown() or os.clock() - (CityMapUi.lastKey or -1) < 0.2) then
			return
		end
		if open and open.Parent and open.Name ~= "WorldMap" then
			return
		end
		worldMapPanel()
	end)
	Warp.open = pick
	Warp.go = function(to: string, name: string?): boolean
		if busy or me:GetAttribute("NeedsPlot") == true then
			return false
		end
		task.spawn(go, to, name)
		return true
	end
	if ctx.column then
		ctx.column(holder, 4)
	end
	-- Shown with the HUD's Drive button (hidden while editing, in the tutorial, or picking a plot).
	local drive = ctx.gui:FindFirstChild("Walk") :: GuiObject?
	local function showButton()
		holder.Visible = me:GetAttribute("NeedsPlot") ~= true and (drive == nil or drive.Visible)
	end
	showButton()

	-- Taps on a pad open the picker (its ClickDetector).
	local wired: { [Instance]: boolean } = {}
	local function wire()
		for _, p in all do
			local click = p.model.PrimaryPart and p.model.PrimaryPart:FindFirstChildOfClass("ClickDetector")
			if click and not wired[click] then
				wired[click] = true
				click.MouseClick:Connect(pick)
			end
		end
	end
	wire()

	local last = 0
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		-- The button's swirl turns slowly, now and then.
		spin.Rotation = math.sin(t * 1.3) * 18
		if #all == 0 then
			if t - last >= 0.2 then
				last = t
				lookAgain(t)
				showButton()
			end
			return
		end
		-- The pads near the camera come alive.
		local cam = workspace.CurrentCamera
		local eye = if cam then cam.CFrame.Position else Vector3.zero
		for _, p in all do
			if (p.at - eye).Magnitude > ANIMATE or not p.model.Parent then
				continue
			end
			for _, h in p.halos do
				local bob = math.sin(t * 1.6 + h.phase) * 0.8
				h.model:PivotTo(h.base * CFrame.new(0, bob, 0) * CFrame.Angles(0, t * h.speed, 0))
			end
			if p.portal then
				p.portal.Color = Color3.fromHSV((0.55 + math.sin(t * 0.5 + p.at.X) * 0.12) % 1, 0.6, 1)
			end
		end
		-- Five times a second: are they standing (or driving) on a pad?
		if t - last < 0.2 then
			return
		end
		last = t
		lookAgain(t)
		showButton()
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
