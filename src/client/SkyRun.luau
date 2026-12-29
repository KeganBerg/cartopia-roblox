--!strict
-- The Rooftop Run and the Sky Climb on this player's screen (the course is shared/SkyRun; the
-- server's SideQuests checks the checkpoints and pays). Built on this client only near the course,
-- cell by cell round the player, a few hundred parts a frame so it never hitches:
--
--   - the course's pieces (fire escape, ladders, billboards, crane, scaffolds, the spire's stair,
--     the floating models of the Sky Climb, the Summit), in a "SkyRun" folder that carries the
--     RoofKeep attribute so client/Lifts leaves it standing on the tower roofs;
--   - each floating model from the game's own catalog, its meshes see-through to the avatar (the
--     invisible "Hit" box under its roof is what you stand on);
--   - the checkpoints: step on one and its flag and ring turn green (a toast says which); fall
--     from above it and the screen drops to black and puts you back on it;
--   - at the dumpster under the fire escape, an E prompt back up to your furthest checkpoint (once
--     you've reached one); at the Summit, an E prompt back down to the street;
--   - while you're up on it, an EXIT button (client/FootExit, drawn by client/GetIn) back down to
--     the alley by the dumpster, your checkpoints kept.
--   Phones and low graphics leave out the extra detail (pieces marked fine) and build less far.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sky = require(Shared:WaitForChild("SkyRun")) :: any
local SunCloth = require(Shared:WaitForChild("SunCloth")) :: any
local SeasonDress = require(Shared:WaitForChild("SeasonDress")) :: any
local SEASON = (require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any).SEASON
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local LowBench = require(Shared:WaitForChild("LowBench")) :: any
local Paint = require(Shared.Models:WaitForChild("Paint")) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Motion = require(script.Parent.Motion) :: any
local Ui = require(script.Parent.Ui) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Detail = require(script.Parent.Detail) :: any
local FootExit = require(script.Parent.FootExit) :: any
local CheckpointWarp = require(script.Parent.CheckpointWarp) :: any

local SkyRun = {}
SkyRun.step = nil :: ((dt: number) -> ())?

local BUDGET = 240 -- parts built a frame
local CELL = 64 -- studs: the course is built in cubes this big
local BIG = 48 -- pieces longer than this are built by how near their nearest side is (their middle can be far off)
local GREEN = Color3.fromHex("#66bb6a")

local player = Players.LocalPlayer

local function material(name: string?): Enum.Material
	if name then
		local ok, m = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and m then
			return m
		end
	end
	return Enum.Material.SmoothPlastic
end

local function make(p: any): BasePart
	local part: BasePart
	local cf = CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(p.rx or 0, 0, p.rz or 0)
	if p.s == "Truss" then
		-- (What an avatar climbs: a truss's sides come in 2s, so it's made a little taller, its top
		-- kept level with what you step off onto.)
		local t = Instance.new("TrussPart")
		t.Style = Enum.Style.NoSupports
		local h = math.max(2, math.ceil(p.h / 2) * 2)
		t.Size = Vector3.new(2, h, 2)
		cf = cf * CFrame.new(0, p.h / 2 - h / 2, 0)
		part = t
	elseif p.s == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local q = Instance.new("Part")
		if p.s == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif p.s == "Ball" then
			q.Shape = Enum.PartType.Ball
		elseif p.s == "Egg" then
			-- (A stretched ball: a box with a sphere mesh fitted to it.)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = q
		end
		part = q
	end
	part.Name = p.n
	part.Anchored = true
	if p.s ~= "Truss" then
		part.Size = Vector3.new(p.w, p.h, p.d)
	end
	part.CFrame = cf
	part.Color = Color3.fromHex(p.c)
	part.Material = material(p.m)
	part.MaterialVariant = SunCloth.of(p.n, p.m, p.shade) or ""
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = p.solid == true
	part.CanQuery = p.solid == true
	part.CanTouch = false
	part.CastShadow = p.solid == true and not p.t and p.s ~= "Truss"
	if p.t then
		part.Transparency = p.t
	end
	if p.text then
		local gui = Instance.new("SurfaceGui")
		gui.Face = (Enum.NormalId :: any)[p.textFace or "Front"]
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = if p.sign then 24 else 40
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(0.92, 0.8)
		label.Position = UDim2.fromScale(0.04, 0.1)
		label.Text = p.text
		label.TextScaled = true
		label.TextWrapped = true
		label.TextColor3 = if p.tc then Color3.fromHex(p.tc) else Color3.new(1, 1, 1)
		-- (The note on the roof is handwritten.)
		label.FontFace = Font.fromEnum(if p.font == "hand" then Enum.Font.PermanentMarker else Enum.Font.LuckiestGuy)
		if p.font ~= "hand" then
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = if p.sign then 3 else 2
			stroke.Color = Color3.fromHex("#1b1b1b")
			stroke.Transparency = 0.2
			stroke.Parent = label
		end
		label.Parent = gui
		gui.Parent = part
		if p.font ~= "hand" then
			-- (Luckiest Guy's capitals ride high in their line: keep the words in the sign's middle.)
			SignText.centre(label, "LuckiestGuy")
		end
	end
	if p.light then
		local l = Instance.new("PointLight")
		l.Range = p.light.range
		l.Brightness = p.light.brightness * 0.6
		l.Color = Color3.fromHex(p.light.colour)
		l.Shadows = false
		l.Parent = part
	end
	return part
end

local function toast(text: string)
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(4, function()
		Motion.out(t)
	end)
end

local function sfx(name: string)
	pcall(function()
		local f = Sfx[name]
		if type(f) == "function" then
			f()
		end
	end)
end

-- A soft fade to a colour and back while the player's moved.
local function flash(colour: string, fade: number): Frame?
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SkyRunFade"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.fromHex(colour)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = gui
	gui.Parent = pg
	TweenService:Create(f, TweenInfo.new(fade, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
	return f
end
local function unflash(f: Frame?)
	if not f then
		return
	end
	local t = TweenService:Create(f, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = 1 })
	t.Completed:Connect(function()
		if f.Parent then
			(f.Parent :: Instance):Destroy()
		end
	end)
	t:Play()
end

local function prompt(parent: BasePart, action: string, object: string, distance: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = distance
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function anchor(parent: Instance, name: string, x: number, y: number, z: number): Part
	local a = Instance.new("Part")
	a.Name = name
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(2, 2, 2)
	a.CFrame = CFrame.new(x, y, z)
	a.Parent = parent
	return a
end

-- One floating model from the catalog, or nil while its meshes are still on their way.
local function model(m: any, standTop: number): Model?
	if not Builder.complete(m.name) then
		return nil
	end
	local mm = Builder.build(m.name) :: Model?
	if not mm then
		return nil
	end
	if Builder.boxed(mm) then
		mm:Destroy()
		return nil
	end
	if m.name == LowBench.NAME then
		LowBench.set(mm, LowBench.LOW)
	end
	if m.paint then
		pcall(function()
			Paint.apply(mm, Paint.jobOf({ color = m.paint }))
		end)
	end
	if math.abs(m.scale - 1) > 1e-3 then
		mm:ScaleTo(mm:GetScale() * m.scale)
	end
	mm:PivotTo(CFrame.new(m.x, m.y, m.z) * CFrame.Angles(0, m.yaw, 0))
	for _, d in mm:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			-- (Its meshes collide as their whole boxes: the invisible Hit is what you stand on. Its
			-- plain parts standing up off the roof, a chimney or a sign, stay solid to bump into.)
			local solid = false
			if not d:IsA("MeshPart") then
				local bottom = d.CFrame.Position.Y - d.Size.Y / 2
				solid = bottom >= standTop - 0.3 and d.Size.X * d.Size.Z > 1
			end
			d.CanCollide = solid
			d.CanQuery = solid
			d.CastShadow = false
		end
	end
	mm:SetAttribute("RoofKeep", true)
	return mm
end

function SkyRun.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		while not Sky.prepare(0.004) do
			task.wait()
		end

		local checks = Sky.checks()
		local stands = Sky.stands()
		local nRoof = #Sky.rooftopChecks()
		local checkOf: { [number]: number } = {} -- stand index -> checkpoint
		for i, c in checks do
			checkOf[c.stand] = i
		end

		-- The pieces and models, by cell; long ones apart (built whenever near).
		local cells: { [string]: { pieces: { any }, models: { any }, cx: number, cy: number, cz: number } } = {}
		local big: { any } = {}
		local function cellOf(x: number, y: number, z: number)
			local cx, cy, cz = math.floor(x / CELL), math.floor(y / CELL), math.floor(z / CELL)
			local k = `{cx},{cy},{cz}`
			local c = cells[k]
			if not c then
				c = { pieces = {}, models = {}, cx = cx, cy = cy, cz = cz }
				cells[k] = c
			end
			return c
		end
		for _, p in Sky.pieces() do
			if math.max(p.w, p.h, p.d) > BIG then
				table.insert(big, p)
			else
				table.insert(cellOf(p.x, p.y, p.z).pieces, p)
			end
		end
		for _, m in Sky.models() do
			table.insert(cellOf(m.x, m.y, m.z).models, m)
		end

		local folder: Folder? = nil
		local shown: { [string]: Folder } = {}
		local pending: { { m: any, at: Folder } } = {} -- models waiting on their meshes
		local queue: { string } = {}
		local queued: { [string]: boolean } = {}
		local tagged: { [string]: { BasePart } } = {}
		-- The long pieces built (by their index in `big`), and those waiting. (Each is built by how
		-- near its bounding ball comes, in 3D: the Sky Climb's big clouds stood thousands of studs
		-- over the city, so building them all whenever near the course on the map hung a column of
		-- floating blobs over downtown.)
		local bigShown: { [number]: BasePart } = {}
		local bigQueue: { number } = {}
		local bigQueued: { [number]: boolean } = {}
		-- (The Rooftop Run's own long pieces, the crane's jib and the billboards' frames, are kept
		-- whenever near on the map as before: from the street they're what you see of the way up.)
		local roofChecks = Sky.rooftopChecks()
		local nestY = roofChecks[#roofChecks].y
		local bigR: { number } = {}
		for i, p in big do
			bigR[i] = if p.y - p.h / 2 < nestY + 20 then math.huge else math.sqrt(p.w * p.w + p.h * p.h + p.d * p.d) / 2
		end
		local longFolder: Folder? = nil
		local prompts: { [string]: ProximityPrompt } = {}

		-- The checkpoints reached: the furthest by the quests (the server's), and the last one
		-- stepped on (where a fall brings you back to).
		local function furthest(): number
			local prog = Quests.decode(player:GetAttribute("SideQuests") :: string?)
			local best = 0
			local r = prog["rooftop"] or 0
			if r >= Quests.DONE then
				best = nRoof
			elseif r >= 3 then
				best = r - 2
			end
			local s = prog["skyclimb"] or 0
			if s >= Quests.DONE then
				best = #checks
			elseif s >= 3 then
				best = math.max(best, nRoof + s - 2)
			end
			return math.min(best, #checks)
		end
		local last = 0 -- (0: none yet this time)
		local lit: { [number]: boolean } = {}

		local function paintCheck(i: number)
			for _, tag in { `check:{i}`, `flag:{i}` } do
				for _, part in (tagged[tag] or {}) :: { BasePart } do
					part.Color = GREEN
				end
			end
		end
		local function light(i: number)
			if lit[i] then
				return
			end
			lit[i] = true
			paintCheck(i)
		end
		local function lightAll()
			for i = 1, math.max(furthest(), last) do
				light(i)
			end
		end

		local function refresh()
			local best = furthest()
			lightAll()
			local back = prompts.back
			if back then
				back.Enabled = best > 0
				if best > 0 then
					back.ObjectText = checks[best].label
				end
			end
		end

		local low = Detail.low()
		local function add(p: any, into: Instance): BasePart?
			if p.fine and low then
				return nil
			end
			local part = make(p)
			if p.tag then
				tagged[p.tag] = tagged[p.tag] or {}
				table.insert(tagged[p.tag], part)
				local i = tonumber(string.match(p.tag, "^%a+:(%d+)$"))
				if i and lit[i] then
					part.Color = GREEN
				end
			end
			part.Parent = into
			-- (The window boxes and planters in the season: snow on them in winter.)
			SeasonDress.part(part, SEASON)
			return part
		end

		local building = false
		local function work()
			if building then
				return
			end
			building = true
			local count = 0
			local function bump()
				count += 1
				if count % BUDGET == 0 then
					task.wait()
				end
			end
			while folder and (#queue > 0 or #bigQueue > 0) do
				local f = folder :: Folder
				if #bigQueue > 0 then
					if not (longFolder and longFolder.Parent == f) then
						local into = Instance.new("Folder")
						into.Name = "Long"
						into.Parent = f
						longFolder = into
					end
					local i = table.remove(bigQueue, 1) :: number
					bigQueued[i] = nil
					if not bigShown[i] then
						local part = add(big[i], longFolder :: Folder)
						if part then
							bigShown[i] = part
						end
						bump()
					end
					continue
				end
				local k = table.remove(queue, 1) :: string
				queued[k] = nil
				local c = cells[k]
				if c and not shown[k] then
					local into = Instance.new("Folder")
					into.Name = k
					into.Parent = f
					shown[k] = into
					for _, p in c.pieces do
						if folder ~= f or shown[k] ~= into then
							break
						end
						add(p, into)
						bump()
					end
					for _, m in c.models do
						table.insert(pending, { m = m, at = into })
					end
				end
			end
			-- Models whose meshes have come.
			for i = #pending, 1, -1 do
				local e = pending[i]
				if not e.at.Parent then
					table.remove(pending, i)
				else
					local s = stands[e.m.stand]
					local mm = model(e.m, if s then s.top else e.m.y)
					if mm then
						mm.Parent = e.at
						table.remove(pending, i)
						count += 20
						if count % BUDGET < 20 then
							task.wait()
						end
					end
				end
			end
			building = false
		end

		local function clearAll()
			if folder then
				folder:Destroy()
			end
			folder = nil
			table.clear(shown)
			table.clear(pending)
			table.clear(queue)
			table.clear(queued)
			table.clear(tagged)
			table.clear(prompts)
			table.clear(bigShown)
			table.clear(bigQueue)
			table.clear(bigQueued)
			longFolder = nil
		end

		local function teleport(to: CFrame, colour: string)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not (character and root and humanoid) then
				return
			end
			if player:GetAttribute("Driving") == true or humanoid.SeatPart then
				toast("Hop out of the car first 🚗")
				return
			end
			task.spawn(function()
				local f = flash(colour, 0.25)
				task.wait(0.3)
				-- (Held there till its floor is built: the cells up there build round you.)
				CheckpointWarp.place(character, to, nil, 5)
				task.wait(0.25)
				unflash(f)
			end)
		end
		-- EXIT (client/FootExit): back down to the alley, facing the dumpster (its prompt takes you
		-- back up to your furthest checkpoint).
		local exitWay = {
			icon = "🏙",
			title = "Leave the parkour?",
			body = "Back down to the street. Checkpoints saved.",
			leave = function()
				local w = Sky.WARP
				last = 0
				teleport(CFrame.lookAt(Vector3.new(w.x, w.y + 3, w.z), Vector3.new(w.lx, w.y + 3, w.lz)), "#000000")
			end,
		}
		local function onCheck(i: number): CFrame
			local c = checks[i]
			return CFrame.new(c.x, c.y + 3.2, c.z) * CFrame.Angles(0, c.ry + math.pi / 2, 0)
		end

		local function makeFolder()
			local f = Instance.new("Folder")
			f.Name = "SkyRun"
			-- (Standing on tower roofs on purpose: client/Lifts hides what's on a roof otherwise.)
			f:SetAttribute("RoofKeep", true)
			f.Parent = workspace
			folder = f
			-- The way back up, at the dumpster: to your furthest checkpoint.
			local fe = Sky.FIRE_ESCAPE
			local a = anchor(f, "BackUp", fe.x, fe.y + 3, fe.z)
			local back = prompt(a, "Climb back up", "", 12)
			back.Triggered:Connect(function()
				local best = furthest()
				if best > 0 then
					last = best
					teleport(onCheck(best), "#000000")
				end
			end)
			prompts.back = back
			-- And down from the Summit.
			local s = Sky.SUMMIT
			local d = anchor(f, "WayDown", s.x, s.y + 3, s.z)
			local down = prompt(d, "Back down to the city", "The Summit", 14)
			down.Triggered:Connect(function()
				local w = Sky.WARP
				teleport(CFrame.lookAt(Vector3.new(w.x, w.y + 3, w.z), Vector3.new(w.lx, w.y + 3, w.lz)), "#ffffff")
			end)
			refresh()
		end

		player:GetAttributeChangedSignal("SideQuests"):Connect(refresh)

		-- Which cells to show round a point: within `near` (3D), dropped past `far`.
		local function want(p: Vector3, near: number, far: number)
			local r = math.ceil(near / CELL)
			local px, py, pz = math.floor(p.X / CELL), math.floor(p.Y / CELL), math.floor(p.Z / CELL)
			for cx = px - r, px + r do
				for cy = py - r, py + r do
					for cz = pz - r, pz + r do
						local k = `{cx},{cy},{cz}`
						if cells[k] and not shown[k] and not queued[k] then
							local mid = Vector3.new((cx + 0.5) * CELL, (cy + 0.5) * CELL, (cz + 0.5) * CELL)
							if (mid - p).Magnitude < near + CELL * 0.87 then
								queued[k] = true
								table.insert(queue, k)
							end
						end
					end
				end
			end
			for k, into in shown do
				local c = cells[k]
				local mid = Vector3.new((c.cx + 0.5) * CELL, (c.cy + 0.5) * CELL, (c.cz + 0.5) * CELL)
				if (mid - p).Magnitude > far + CELL * 0.87 then
					into:Destroy()
					shown[k] = nil
					for _, p2 in c.pieces do
						if p2.tag then
							tagged[p2.tag] = nil
						end
					end
				end
			end
			-- The long pieces: by their nearest side.
			for i, bp in big do
				if bp.fine and low then
					continue
				end
				local d = (Vector3.new(bp.x, bp.y, bp.z) - p).Magnitude - bigR[i]
				local part = bigShown[i]
				if part then
					if d > far then
						part:Destroy()
						bigShown[i] = nil
						if bp.tag then
							tagged[bp.tag] = nil
						end
					end
				elseif d < near and not bigQueued[i] then
					bigQueued[i] = true
					table.insert(bigQueue, i)
				end
			end
			-- Nearest first.
			table.sort(queue, function(a, b)
				local ca, cb = cells[a], cells[b]
				local da = (Vector3.new((ca.cx + 0.5) * CELL, (ca.cy + 0.5) * CELL, (ca.cz + 0.5) * CELL) - p).Magnitude
				local db = (Vector3.new((cb.cx + 0.5) * CELL, (cb.cy + 0.5) * CELL, (cb.cz + 0.5) * CELL) - p).Magnitude
				return da < db
			end)
		end

		local banner: any = nil
		local placeBanner = script.Parent:FindFirstChild("PlaceBanner")
		if placeBanner then
			pcall(function()
				banner = require(placeBanner :: any)
			end)
		end
		local greeted: { [string]: boolean } = {}
		local function greet(id: string, title: string, sub: string, icon: string)
			if greeted[id] then
				return
			end
			greeted[id] = true
			if banner and type(banner.show) == "function" then
				pcall(banner.show, title, sub, icon, true)
			end
		end

		-- Falls: where one started, and the rescue under way.
		local fallFrom: number? = nil
		local rescuing = false
		local tickWait = 0
		local function step(dt: number)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local cam = workspace.CurrentCamera
			local p = if root then root.Position elseif cam then cam.CFrame.Position else nil
			if not p then
				return
			end

			-- A fall from at or above the last checkpoint, well past it: back onto it.
			if root and humanoid and folder and last > 0 and not rescuing then
				local falling = humanoid:GetState() == Enum.HumanoidStateType.Freefall
				local c = checks[last]
				-- A fall that ends off the course, well under the checkpoint (the street under the
				-- podium roof, a roof that isn't part of the run): back onto it too. (Studio test
				-- 2026-12-21: from the podium roof the street is only 45 under it, so the deep-fall
				-- rule below never fired and you stayed on the street.)
				local landedOff = false
				if falling then
					fallFrom = math.max(fallFrom or p.Y, p.Y)
				elseif fallFrom then
					landedOff = fallFrom >= c.y - 40 and p.Y < c.y + 3.2 - Sky.LANDED_OFF and Sky.onRun(p.X, p.Y - 3, p.Z) == nil
					if not landedOff then
						fallFrom = nil
					end
				end
				-- (Not past the Summit: from there a jump off is the way down.)
				if fallFrom and last < #checks and fallFrom >= c.y - 40 and (landedOff or (falling and p.Y < math.min(fallFrom, c.y) - 45 and root.AssemblyLinearVelocity.Y < -60)) then
					rescuing = true
					sfx("error")
					local f = flash("#000000", 0.2)
					task.delay(0.25, function()
						if character and character.Parent then
							CheckpointWarp.place(character, onCheck(last), nil, 5)
						end
						fallFrom = nil
						toast(`Back to {checks[last].label} 🚩`)
						task.wait(0.3)
						unflash(f)
						rescuing = false
					end)
				elseif not falling then
					fallFrom = nil
				end
			end

			tickWait -= dt
			if tickWait > 0 then
				return
			end
			tickWait = 0.25
			-- Up on the course (over the alley, in its blocks or the sky over the big tower): EXIT.
			local up = root ~= nil and not rescuing and p.Y > Sky.FIRE_ESCAPE.y + 9 and Sky.inside(p.X, p.Y, p.Z, 30)
			FootExit.set("skyrun", if up then exitWay else nil)
			if not Sky.near(p.X, p.Z) then
				if folder then
					clearAll()
				end
				return
			end
			if not folder then
				makeFolder()
			end
			local near = if low then 220 else 320
			want(p, near, near + 120)
			if #queue > 0 or #bigQueue > 0 or #pending > 0 then
				task.spawn(work)
			end
			-- On a checkpoint: it's lit, and it's where a fall brings you back to.
			if root then
				local si = Sky.onRun(p.X, p.Y - 3, p.Z)
				if si then
					if si >= 3 then
						greet("rooftop", "The Rooftop Run", "Up is the only way", "🏙")
					end
					if si > Sky.SKY_FROM then
						greet("sky", "The Sky Climb", "Only up from here", "☁️")
					end
					local i = checkOf[si]
					if i and i ~= last then
						local first = not lit[i]
						last = i
						light(i)
						if first then
							toast(`{checks[i].label}! Checkpoint ✓`)
							sfx("unlock")
						end
					end
				end
			end
		end
		-- (tools/emulate/skyrun.luau steps it by hand: no frames there.)
		SkyRun.step = step
		RunService.Heartbeat:Connect(step)
		player.CharacterAdded:Connect(function()
			rescuing = false
			fallFrom = nil
		end)
	end)
end

return SkyRun
