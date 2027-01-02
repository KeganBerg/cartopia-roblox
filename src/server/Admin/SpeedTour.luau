--!strict
-- The phone speed check (Kegan, 2026-12-29): one tap and the game takes itself round twelve places,
-- times how smoothly this phone draws each one, and sends the readings by itself (Admin/SpeedReports).
-- Only an admin's screen ever has this script (server/Admin copies it in beside the panel).
--
-- At each stop: a cover while the place comes in, then the game as a player sees it while it's timed.
-- Where it isn't smooth, a few things are taken out of the picture one at a time for a second and a
-- half each (shadows, the far land, signs...), so the readings say WHAT is slow there, not only that
-- it is. Everything taken out is put back, also when the tour's stopped or fails.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local SpeedCheck = require(script.Parent:WaitForChild("SpeedCheck")) :: any
local player = Players.LocalPlayer

local SpeedTour = {}

export type Deps = {
	Ui: any,
	Icons: any,
	TownCamera: any,
	CarDrive: any,
	-- The admin remote: (op, ...) -> ok, result.
	call: (...any) -> (boolean, any),
}

local SETTLE = 10 -- seconds a place gets to come in before it's timed
local HOLD = 8 -- seconds it's timed for
local OUT = 1.5 -- seconds each thing is out of the picture for
local BREATH = 0.5 -- and before that's timed
local SMOOTH = 18.5 -- a middle frame under this many ms is as good as 60 a second
local LOOK_INTO = 4 -- most stops looked into
local SECTORS = 8

SpeedTour.running = false
local stopped = false

-- ---- Timing --------------------------------------------------------------------------------------
local function stat(name: string): number
	local ok, v = pcall(function()
		return (Stats :: any)[name]
	end)
	return if ok and type(v) == "number" then v else 0
end
local function r1(x: number): number
	return math.floor(x * 10 + 0.5) / 10
end

-- Times every frame for `secs`: the frames themselves and what Roblox says about them.
local function sample(secs: number, each: ((number) -> ())?): any
	local times: { number } = {}
	local gpu, cpu, beat, draws, tris, shadow = 0, 0, 0, 0, 0, 0
	local away = 0
	local t0 = os.clock()
	local last = t0
	while os.clock() - t0 < secs and not stopped do
		RunService.PreRender:Wait()
		local t = os.clock()
		local gap = t - last
		last = t
		if gap > 3 then
			away += 1 -- (The phone was doing something else.)
			t0 += gap
			continue
		end
		table.insert(times, gap)
		if each then
			each(gap)
		end
		gpu += stat("RenderGPUFrameTime")
		cpu += stat("RenderCPUFrameTime")
		beat += stat("HeartbeatTime")
		draws += stat("SceneDrawcallCount")
		tris += stat("SceneTriangleCount")
		shadow += stat("ShadowsDrawcallCount")
	end
	local out = SpeedCheck.sum(times)
	local n = math.max(#times, 1)
	out.gpu, out.cpu, out.beat = r1(gpu / n * 1000), r1(cpu / n * 1000), r1(beat / n * 1000)
	out.draws, out.tris, out.shadow = math.floor(draws / n), math.floor(tris / n), math.floor(shadow / n)
	out.away = away
	return out
end

local TAGS = { "LuaHeap", "Instances", "PhysicsParts", "GraphicsMeshParts", "GraphicsParts", "GraphicsTexture", "GraphicsSpatialHash", "Sounds", "Script", "Signals", "Gui", "TerrainVoxels", "Animation" }
local function memory(): any
	local out: { [string]: number } = { all = math.floor(Stats:GetTotalMemoryUsageMb()) }
	for _, name in TAGS do
		pcall(function()
			out[name] = math.floor(Stats:GetMemoryUsageMbForTag((Enum.DeveloperMemoryTag :: any)[name]))
		end)
	end
	return out
end

local function all(under: Instance?, test: (any) -> boolean): { Instance }
	local l = {}
	for _, d in (under or workspace):GetDescendants() do
		if test(d) then
			table.insert(l, d)
		end
	end
	return l
end

local function census(): any
	local n = { parts = 0, casting = 0, lights = 0, particles = 0, signs = 0, decals = 0 }
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") then
			n.parts += 1
			if d.CastShadow and d.Transparency < 1 then
				n.casting += 1
			end
		elseif d:IsA("Light") then
			n.lights += if d.Enabled then 1 else 0
		elseif d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
			n.particles += if (d :: any).Enabled then 1 else 0
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
			n.signs += 1
		elseif d:IsA("Decal") then
			n.decals += 1
		end
	end
	return n
end

-- ---- Taking things out of the picture ------------------------------------------------------------
type Undo = () -> ()
-- What's out right now, put back whatever happens (SpeedTour's `restore`).
local undos: { [Undo]: boolean } = {}
-- Kept off while it's timed: the game sets some of these again every frame.
local hold: { [Instance]: { [string]: any } } = {}

local function undoable(back: Undo): Undo
	undos[back] = true
	return function()
		if undos[back] then
			undos[back] = nil
			back()
		end
	end
end
local function set(list: { Instance }, prop: string, value: any): Undo
	local was = {}
	for i, d in list do
		pcall(function()
			was[i] = (d :: any)[prop];
			(d :: any)[prop] = value
		end)
	end
	return undoable(function()
		for i, d in list do
			pcall(function()
				(d :: any)[prop] = was[i]
			end)
		end
	end)
end
local function held(list: { Instance }, prop: string, value: any): Undo
	for _, d in list do
		hold[d] = { [prop] = value }
	end
	local back = set(list, prop, value)
	return undoable(function()
		for _, d in list do
			hold[d] = nil
		end
		back()
	end)
end
local function restore()
	table.clear(hold)
	-- (Undoing one can undo another: each is taken off the list first.)
	local back = next(undos)
	while back do
		undos[back] = nil
		pcall(back)
		back = next(undos)
	end
end

-- The camera held at a spot (nil: the game's own).
local view: CFrame? = nil

local THINGS: { { name: string, out: () -> Undo } } = {
	{ name = "shadows", out = function()
		return held({ Lighting }, "GlobalShadows", false)
	end },
	{ name = "effects", out = function()
		local l = all(Lighting, function(d)
			return d:IsA("PostEffect") and d.Enabled
		end)
		local cam = workspace.CurrentCamera
		if cam then
			for _, d in all(cam, function(d)
				return d:IsA("PostEffect") and d.Enabled
			end) do
				table.insert(l, d)
			end
		end
		return held(l, "Enabled", false)
	end },
	{ name = "farland", out = function()
		local l = {}
		for _, name in { "Horizon", "HorizonCity", "HorizonMovers" } do
			local f = workspace:FindFirstChild(name)
			if f then
				for _, d in all(f, function(d)
					return d:IsA("BasePart") or d:IsA("Decal")
				end) do
					table.insert(l, d)
				end
			end
		end
		return set(l, "LocalTransparencyModifier", 1)
	end },
	{ name = "particles", out = function()
		return set(all(nil, function(d)
			return (d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail")) and d.Enabled
		end), "Enabled", false)
	end },
	{ name = "lights", out = function()
		return set(all(nil, function(d)
			return d:IsA("Light") and d.Enabled
		end), "Enabled", false)
	end },
	{ name = "signs", out = function()
		return set(all(nil, function(d)
			return (d:IsA("SurfaceGui") or d:IsA("BillboardGui")) and d.Enabled
		end), "Enabled", false)
	end },
	{ name = "buttons", out = function()
		return set(all(player:FindFirstChildOfClass("PlayerGui") :: Instance, function(d)
			return d:IsA("ScreenGui") and d.Enabled
		end), "Enabled", false)
	end },
	-- (Straight up at the sky: what a frame costs with next to nothing to draw, so the rest of it is
	-- the game's own scripts and physics.)
	{ name = "everything", out = function()
		local was = view
		if was then
			view = CFrame.lookAt(was.Position, was.Position + Vector3.new(0.01, 1, 0))
		end
		return undoable(function()
			view = was
		end)
	end },
}

-- ---- The screen ----------------------------------------------------------------------------------
type Cover = { show: (stop: any, i: number) -> (), hide: () -> (), done: (words: { { string } }, sent: boolean) -> (), destroy: () -> () }

function SpeedTour.cover(d: Deps, parent: Instance): Cover
	local Ui = d.Ui
	local gui = Ui.new("ScreenGui", { Name = "SpeedTour", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 2000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = parent })
	-- A sheet over everything, which slides in from the right and out to the left.
	local sheet = Ui.new("TextButton", { Name = "Sheet", Text = "", AutoButtonColor = false, Active = true, Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Visible = false, Parent = gui }, {
		Ui.gradient("#2f6fd6", "#14213d"),
	})
	local page = Ui.new("Frame", { Name = "Page", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(560, 400), BackgroundTransparency = 1, Parent = sheet })
	local scale = Ui.new("UIScale", { Parent = page })
	local function fit()
		local v = gui.AbsoluteSize
		local cam = workspace.CurrentCamera
		if (v.X < 2 or v.Y < 2) and cam then
			v = cam.ViewportSize
		end
		if v.X >= 2 and v.Y >= 2 then
			scale.Scale = math.clamp(math.min(v.X / 640, v.Y / 440), 0.5, 1.4)
		end
	end
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local function slide(to: number)
		TweenService:Create(sheet, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromScale(to, 0) }):Play()
	end
	local up = false
	local function rise()
		if not up then
			up = true
			sheet.Position = UDim2.fromScale(1, 0)
			sheet.Visible = true
			slide(0)
		end
	end
	local function clear()
		for _, c in page:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
	end

	return {
		show = function(stop: any, i: number)
			clear()
			local n = #SpeedCheck.STOPS
			Ui.emojiIcon({ Name = "Icon", Text = if string.find(stop.icon, "\u{FE0F}", 1, true) then stop.icon else stop.icon .. "\u{FE0F}", TextSize = 84, Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 96), Parent = page })
			Ui.text({ Name = "Place", Text = stop.name, TextSize = 44, Stroke = 2, Shadow = 3, Position = UDim2.fromOffset(0, 132), Size = UDim2.new(1, 0, 0, 56), Parent = page })
			Ui.text({ Name = "Count", Text = `Stop {i} of {n}`, TextSize = 24, Stroke = 1.5, Position = UDim2.fromOffset(0, 192), Size = UDim2.new(1, 0, 0, 34), Parent = page })
			local bar = Ui.new("Frame", { Name = "Bar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 244), Size = UDim2.fromOffset(420, 24), BackgroundColor3 = Ui.LINE, Parent = page }, { Ui.corner(12), Ui.stroke(2.5, Ui.LINE) })
			local fill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(i / n, 1), BackgroundColor3 = Ui.WHITE, Parent = bar }, { Ui.corner(12), Ui.gradient("#8ef05c", "#2fae35") })
			Ui.barFill(fill, 24)
			Ui.buy({ Name = "Stop", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 306), Size = UDim2.fromOffset(200, 52), Parent = page }, "STOP", "broke", function()
				stopped = true
			end, 24)
			rise()
		end,
		hide = function()
			if up then
				up = false
				slide(-1)
				task.wait(0.4)
				sheet.Visible = up
			end
		end,
		done = function(words: { { string } }, sent: boolean)
			clear()
			Ui.text({ Name = "Title", Text = "All done, thank you!", TextSize = 44, Stroke = 2, Shadow = 3, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 56), Parent = page })
			for i, w in words do
				local row = Ui.new("Frame", { Name = "Row", Position = UDim2.fromOffset(40, 84 + (i - 1) * 62), Size = UDim2.new(1, -80, 0, 52), BackgroundColor3 = Ui.WHITE, Parent = page }, { Ui.corner(14), Ui.stroke(2.5, Ui.LINE) })
				Ui.text({ Name = "What", Text = w[1], Body = true, Weight = "heavy", TextSize = 21, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -150, 1, 0), Parent = row })
				Ui.text({ Name = "Fps", Text = w[2], TextSize = 24, TextColor3 = Ui.BLUE, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 0), Size = UDim2.new(0, 120, 1, 0), Parent = row })
			end
			Ui.text({ Name = "Sent", Text = if sent then "The results sent themselves." else "The results are saved in the game.", Body = true, Weight = "heavy", TextSize = 20, Position = UDim2.fromOffset(0, 272), Size = UDim2.new(1, 0, 0, 30), Parent = page })
			Ui.buy({ Name = "Done", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 320), Size = UDim2.fromOffset(240, 54), Parent = page }, "DONE", "green", function()
				up = false
				slide(-1)
				task.delay(0.4, function()
					player:SetAttribute("SpeedTour", nil)
					gui:Destroy()
				end)
			end, 26)
			rise()
		end,
		destroy = function()
			gui:Destroy()
		end,
	}
end

-- ---- The tour ------------------------------------------------------------------------------------
local function till(secs: number, f: () -> any): boolean
	local t0 = os.clock()
	while os.clock() - t0 < secs do
		if f() then
			return true
		end
		task.wait(0.1)
	end
	return false
end

local function rootPart(): BasePart?
	local c = player.Character
	return if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

-- Goes to a stop. Returns whether it got there.
local function travel(d: Deps, stop: any): boolean
	if stop.how == "town" or stop.how == "street" then
		if d.TownCamera.isWalking() then
			if not d.call("unstick", player.UserId) then
				return false
			end
			return till(10, function()
				return not d.TownCamera.isWalking()
			end)
		end
		return true
	elseif stop.how == "foot" then
		if not d.call("tp", player.UserId, "hub") then
			return false
		end
		if not d.TownCamera.isWalking() then
			d.TownCamera.setWalking(true, true)
		end
		return true
	end
	return d.call("place", player.UserId, stop.place) and till(12, d.CarDrive.isActive)
end

-- What makes the picture slow here: one thing out at a time, timed between two looks at everything.
local function lookInto(): any
	local out = {}
	local before = sample(OUT)
	for i, thing in THINGS do
		if stopped then
			break
		end
		if thing.name == "everything" and not view then
			continue
		end
		local ok, back = pcall(thing.out)
		if not ok then
			continue
		end
		task.wait(BREATH)
		local without = sample(OUT)
		back()
		task.wait(BREATH)
		local after = sample(OUT)
		out[thing.name] = { with = r1((before.mid + after.mid) / 2), without = without.mid, gpu = without.gpu, cpu = without.cpu, draws = without.draws, tris = without.tris, n = i }
		before = after
	end
	return out
end

-- Over the road in the middle of most of the player's buildings, at a driver's height and a half.
local function street(): CFrame?
	local towns = workspace:FindFirstChild("Towns")
	for _, town in if towns then towns:GetChildren() else {} do
		if town:GetAttribute("Owner") ~= player.UserId then
			continue
		end
		local roads, buildings = town:FindFirstChild("Roads"), town:FindFirstChild("Buildings")
		local homes = {}
		for _, b in if buildings then buildings:GetChildren() else {} do
			if b:IsA("Model") then
				table.insert(homes, b:GetPivot().Position)
			end
		end
		local best, most = nil :: Vector3?, -1
		for _, tile in if roads then roads:GetChildren() else {} do
			local asphalt = tile:FindFirstChild("Asphalt")
			if asphalt and asphalt:IsA("BasePart") then
				local at, n = asphalt.Position, 0
				for _, h in homes do
					n += if (h - at).Magnitude < 65 then 1 else 0
				end
				if n > most then
					best, most = at, n
				end
			end
		end
		return if best then CFrame.new(best + Vector3.new(0, 9, 0)) else nil
	end
	return nil
end

-- What the fine detail on a town's buildings and streets costs (client/TownDetail): with it, without, with.
local function detail(): any
	local home = workspace:FindFirstChild("TownDetail")
	if not home then
		return nil
	end
	local parts = all(home, function(d)
		return d:IsA("BasePart") or d:IsA("Decal")
	end)
	local before = sample(OUT)
	local back = set(parts, "LocalTransparencyModifier", 1)
	task.wait(BREATH)
	local without = sample(OUT)
	back()
	task.wait(BREATH)
	local after = sample(OUT)
	return { pieces = #parts, with = r1((before.mid + after.mid) / 2), without = without.mid, drawswith = before.draws, draws = without.draws, triswith = before.tris, tris = without.tris }
end

local function visit(d: Deps, stop: any, cover: Cover, looks: number): (any, boolean)
	local row: any = { stop = stop.id, how = stop.how }
	if stop.how == "drive" and player:GetAttribute("RaceGhost") == nil then
		-- Through the traffic, as in a race (client/Crashes): in Studio it drove into a car.
		player:SetAttribute("RaceGhost", true)
		undoable(function()
			player:SetAttribute("RaceGhost", nil)
		end)
	end
	if not travel(d, stop) then
		row.missed = true
		return row, false
	end
	if stop.how == "street" then
		view = street()
		local cam = workspace.CurrentCamera
		if not view or not cam then
			row.missed = true
			view = nil
			return row, false
		end
		-- (The town view looks through a long lens. And the detail's told where the eye is.)
		held({ cam }, "FieldOfView", 70)
		player:SetAttribute("SpeedView", view)
		undoable(function()
			player:SetAttribute("SpeedView", nil)
		end)
	end
	row.arrive = sample(SETTLE)
	if stopped then
		return row, false
	end
	local root = rootPart()
	cover.hide()
	local slowest = 0
	if stop.how == "town" then
		row.now = sample(HOLD)
	elseif stop.how == "drive" then
		local from = root and root.Position
		local go = RunService.PreSimulation:Connect(function()
			d.CarDrive.setSpeed(SpeedCheck.DRIVE_SPEED)
		end)
		row.now = sample(SpeedCheck.DRIVE)
		go:Disconnect()
		d.CarDrive.setSpeed(0)
		row.studs = if root and from then math.floor((root.Position - from).Magnitude) else 0
	else
		-- All the way round once, from over the player's head.
		local at = if stop.how == "street" and view then view.Position else (if root then root.Position else workspace.CurrentCamera.CFrame.Position) + Vector3.new(0, 9, 0)
		local sums, counts = table.create(SECTORS, 0), table.create(SECTORS, 0)
		local turned = 0
		view = CFrame.new(at)
		row.now = sample(HOLD, function(gap)
			local s = math.min(SECTORS, math.floor(turned / math.pi / 2 * SECTORS) + 1)
			sums[s] += gap
			counts[s] += 1
			turned = math.min(turned + gap / HOLD * math.pi * 2, math.pi * 2 - 0.001)
			view = CFrame.new(at) * CFrame.Angles(0, turned, 0) * CFrame.Angles(-0.08, 0, 0)
		end)
		row.round = {}
		local worst = 0
		for s = 1, SECTORS do
			local ms = if counts[s] > 0 then sums[s] / counts[s] * 1000 else 0
			row.round[s] = r1(ms)
			if ms > worst then
				worst, slowest = ms, s
			end
		end
		view = CFrame.new(at) * CFrame.Angles(0, (slowest - 0.5) / SECTORS * math.pi * 2, 0) * CFrame.Angles(-0.08, 0, 0)
	end
	row.memory = memory()
	row.count = census()
	if stop.how == "street" and not stopped then
		row.detail = detail()
	end
	local looked = false
	if not stopped and looks < LOOK_INTO and stop.how ~= "drive" and stop.id ~= "townagain" and (row.now.mid > SMOOTH or (row.round and row.round[slowest] > SMOOTH)) then
		row.without = lookInto()
		looked = true
	end
	view = nil
	return row, looked
end

function SpeedTour.run(d: Deps)
	if SpeedTour.running then
		return
	end
	SpeedTour.running, stopped = true, false
	player:SetAttribute("SpeedTour", true) -- (nothing pops up meanwhile: client/Picking)
	local cover = SpeedTour.cover(d, player:WaitForChild("PlayerGui"))
	RunService:BindToRenderStep("SpeedTour", Enum.RenderPriority.Last.Value + 8, function()
		for i, props in hold do
			for k, v in props do
				(i :: any)[k] = v
			end
		end
		local cam = workspace.CurrentCamera
		if view and cam then
			cam.CFrame = view
			-- (Lamps near what the camera looks at are the ones Roblox draws.)
			cam.Focus = view * CFrame.new(0, 0, -20)
		end
	end)
	local sent, got = true, {}
	local ok, err = pcall(function()
		assert(d.call("speedBegin"), "the server didn't answer")
		local looks = 0
		for i, stop in SpeedCheck.STOPS do
			cover.show(stop, i)
			task.wait(0.4)
			local row, looked = visit(d, stop, cover, looks)
			restore()
			if stopped then
				break
			end
			looks += if looked then 1 else 0
			row.i = i
			if i == 1 then
				local cam = workspace.CurrentCamera
				local v = cam.ViewportSize
				row.screen = { math.floor(v.X), math.floor(v.Y) }
				row.touch = UserInputService.TouchEnabled
				row.keys = UserInputService.KeyboardEnabled
				row.inset = GuiService:GetGuiInset().Y
				pcall(function()
					row.graphics = tostring(UserSettings():GetService("UserGameSettings").SavedQualityLevel.Name)
				end)
				row.pick = player:GetAttribute("Graphics")
			end
			if row.now then
				table.insert(got, { name = stop.name, fps = row.now.fps })
			end
			-- (On its own thread: the next place doesn't wait for the internet.)
			task.spawn(function()
				local answered, reached = d.call("speedRow", row)
				sent = sent and answered and reached == true
			end)
		end
	end)
	view = nil
	restore()
	RunService:UnbindFromRenderStep("SpeedTour")
	if not ok then
		warn(`[Cartopia] speed check: {err}`)
	end
	if d.TownCamera.isWalking() then
		d.call("unstick", player.UserId)
	end
	if ok and not stopped and #got > 0 then
		task.wait(1)
		d.call("speedDone")
		table.sort(got, function(a, b)
			return a.fps > b.fps
		end)
		local total = 0
		for _, g in got do
			total += g.fps
		end
		local function fps(x: number): string
			return `{math.floor(x + 0.5)} FPS`
		end
		cover.done({ { "Everywhere, on average", fps(total / #got) }, { `Smoothest: {got[1].name}`, fps(got[1].fps) }, { `Slowest: {got[#got].name}`, fps(got[#got].fps) } }, sent)
	else
		cover.hide()
		cover.destroy()
		player:SetAttribute("SpeedTour", nil)
	end
	SpeedTour.running = false
end

-- ---- Asking for it -------------------------------------------------------------------------------
function SpeedTour.phone(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- Once a round, on a phone or tablet: `ask` puts the start card up as soon as the admin's in their
-- town with nothing else on the screen for a few seconds.
function SpeedTour.offer(d: Deps, clear: () -> boolean, ask: () -> ())
	if not SpeedTour.phone() then
		return
	end
	local ok, due = d.call("speedDue")
	if not ok or due ~= true then
		return
	end
	local quiet = 0
	while quiet < 4 do
		task.wait(0.5)
		if SpeedTour.running then
			return
		end
		quiet = if player:GetAttribute("CoverLifted") == true and not d.TownCamera.isWalking() and clear() then quiet + 0.5 else 0
	end
	ask()
end

return SpeedTour
