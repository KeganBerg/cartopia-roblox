--!strict
-- Warp pads (server/World.warpPad): one at the front of every town. Step or drive onto one, tap it,
-- or tap the HUD's 🌀 WARP button, and a picker asks "Where to?": your own town, your town square
-- or the hub plaza on foot (Roblox's own walking), a surprise, the
-- towns of everyone in this server, then your Roblox friends' towns wherever they are (offline or
-- on another server they show as last saved, server/AwayTowns). Picking one warps you there: the
-- screen swirls into spinning rainbow colour, you land at their town's gate, and it clears again.
--
-- This also brings the pads to life near you: the halos spin (each its own way and speed) and
-- bob, and the portal's colour drifts round the rainbow.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local TownCamera = require(script.Parent.Parent.TownCamera)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

local Warp = {}

local RADIUS = 16 -- how close to a pad's middle counts as on it (its disc is 18 across)
-- How far from a pad's middle to step before it can open again: just off its disc (it was 26, a
-- good few steps past the rim, so walking off and back on did nothing; Kegan, 2026-12-11).
local LEAVE = RADIUS + 3
local ANIMATE = 700 -- pads further than this from the camera keep still
local ROW_H = 80
local MAX_FRIENDS = 30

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
		elseif to == "raceway" then
			-- Driven there: the server puts them in their car in the raceway's pit lane.
			local cartopia = game:GetService("ReplicatedStorage"):FindFirstChild("Cartopia")
			local r = cartopia and cartopia:FindFirstChild("Raceway")
			ok = r ~= nil and r:IsA("RemoteEvent")
			if ok then
				(r :: RemoteEvent):FireServer("travel")
				ctx.setVisit(nil)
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
		Ui.text({ Text = o.name, TextSize = 21, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(80, 12), Size = UDim2.new(1, -206, 0, 28), Parent = r })
		Ui.text({ Text = o.line, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Color3.fromHex("#37506a"), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(80, 42), Size = UDim2.new(1, -206, 0, 22), Parent = r })
	end

	local function heading(list: Instance, order: number, text: string)
		Ui.text({ Name = "Heading", Text = text, TextSize = 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 34), Parent = list })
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
		-- On foot: Roblox's own walking, in their town square or on the hub plaza.
		row(list, nextOrder(), { name = "Town center on foot", line = "Walk your town square, by the crates", icon = "🚶", kind = "green", onGo = function()
			go("square", "your town square")
		end })
		row(list, nextOrder(), { name = "Hub", line = "The fountain in the middle of the world", icon = "⛲", onGo = function()
			go("hub", "the hub")
		end })
		row(list, nextOrder(), { name = "Cartopia Raceway", line = "Free laps, the Best Lap board and the Grand Prix", icon = "🏁", onGo = function()
			go("raceway", "the Cartopia Raceway")
		end })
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
	local spin = Ui.text({ Name = "Icon", Text = "🌀", TextSize = 32, Size = UDim2.fromScale(1, 1), Parent = face })
	face:SetAttribute("Tip", "Warp")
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
