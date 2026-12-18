--!strict
-- The Meridian Museum on this player's screen (shared/Museum lays it out; shared/SideQuests
-- "museum" is the Midnight Museum secret; server/Museum checks the plates; the server checks where
-- players are and pays). Built on this client only:
--
--   - from across the city: its shape (the podium, walls, portico and dome);
--   - within a few hundred studs: the whole museum, a few hundred parts a frame; the small stuff
--     (paint on the canvases, the guard's mug, cracks in the boards) only close, and not on
--     phones or low graphics;
--   - the night: the west side door (the riddle's) opens for you after dark once Old Mo's told you
--     his riddle, and from inside the wing whenever you want out; the other two never open;
--   - the heist wing's movers on the server's clock (so everyone sees them alike): the sweeping
--     lasers in the Laser Hall, the laser arms turning over the Spinning Floor's stones;
--   - getting caught (a laser, a creaky board, a fall into the drop, a wrong plate): the screen
--     fades and you're back at the start of that room (no dying: the ice cave's rule);
--   - the plates (asks server/Museum as you step on each; lit ones glow), the vault door rolling
--     aside once they're done, the Nightglass turning slowly on its stand;
--   - the arrival banner the first time you get into the wing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Mu = require(Shared:WaitForChild("Museum")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local Farmland = require(script.Parent.Farmland) :: any
local Motion = require(script.Parent.Motion) :: any
local Ui = require(script.Parent.Ui) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Detail = require(script.Parent.Detail) :: any

local Museum = {}

local BUDGET = 220 -- parts built a frame
local FAR = 2600 -- its shape within this of the museum's middle
local QUEST = "museum"
-- The quest's steps (shared/SideQuests): on step 8 (the side door) after Old Mo's riddle; 12 the
-- plates; 13 (the vault) once they're done.
local DOOR_STEP, PLATES_STEP, VAULT_STEP = 8, 12, 13
local P = Mu.P

local player = Players.LocalPlayer

-- ---------------------------------------------------------------------------------------------
-- Little helpers.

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

local function fade(time: number?): Frame?
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "MuseumFade"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	-- (An alarm's red, not black: you've been caught.)
	f.BackgroundColor3 = Color3.fromHex("#2a0608")
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = gui
	gui.Parent = pg
	TweenService:Create(f, TweenInfo.new(time or 0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
	return f
end
local function unfade(f: Frame?)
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

local function progress(): number
	return Quests.decode(player:GetAttribute("SideQuests") :: string?)[QUEST] or 0
end

local function night(): boolean
	return clock.isNight(DateTime.now().UnixTimestampMillis) == true
end

-- ---------------------------------------------------------------------------------------------

function Museum.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local low = Detail.low()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia", math.huge)
		local event = remotes:WaitForChild("Museum", math.huge) :: RemoteEvent

		-- The block's frame: (a, y, l) in it is the piece's (u, y, v) (shared/Museum).
		local ox, oz = Mu.toWorld(0, 0)
		local frame = CFrame.new(ox, Mu.STREET_Y, oz) * CFrame.Angles(0, Mu.YAW, 0)
		local function at(a: number, y: number, l: number): CFrame
			return frame * CFrame.new(a, y, l)
		end

		local farList, nearList, fineList = {}, {}, {}
		for _, p in Mu.pieces() do
			if p.tier == "far" then
				table.insert(farList, p)
			elseif p.tier == "fine" then
				if not low then
					table.insert(fineList, p)
				end
			else
				table.insert(nearList, p)
			end
		end

		local tagged: { [string]: { BasePart } } = {}
		local base: { [BasePart]: CFrame } = {}
		local function make(p: any, into: Instance): BasePart
			local part = Farmland.make(p, frame) :: BasePart
			if p.light then
				local l = Instance.new("PointLight")
				l.Color = Color3.fromHex(p.light.colour)
				l.Range = p.light.range
				l.Brightness = p.light.brightness
				l.Shadows = false
				l.Parent = part
			end
			if p.tag then
				tagged[p.tag] = tagged[p.tag] or {}
				table.insert(tagged[p.tag], part)
				base[part] = part.CFrame
			end
			part.Parent = into
			return part
		end
		local function forget(m: Instance)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and base[d] then
					base[d] = nil
					for tag, list in tagged do
						local i = table.find(list, d)
						if i then
							table.remove(list, i)
							if #list == 0 then
								tagged[tag] = nil
							end
						end
					end
				end
			end
			m:Destroy()
		end
		local function addAll(list: { any }, into: Instance, still: () -> boolean): boolean
			for i, p in list do
				if not still() then
					return false
				end
				make(p, into)
				if i % BUDGET == 0 then
					task.wait()
				end
			end
			return true
		end

		-- ---- Its shape from far off, and the whole of it close ---------------------------------
		local root = Instance.new("Model")
		root.Name = "MeridianMuseum"
		root.Parent = workspace
		local farModel: Model? = nil
		local nearModel: Model? = nil
		local fineModel: Model? = nil
		local ready = false
		local car: Model? = nil
		local refresh: () -> () = function() end

		local function showFar(on: boolean)
			if on and not farModel then
				local m = Instance.new("Model")
				m.Name = "Shape"
				m.Parent = root
				farModel = m
				task.spawn(addAll, farList, m, function()
					return farModel == m
				end)
			elseif not on and farModel then
				forget(farModel)
				farModel = nil
			end
		end

		-- The Nightglass on its stand (its model arrives with a publish: until then the Wraith
		-- stands in, painted night blue).
		local function makeCar(parent: Instance): Model?
			local made: Model? = nil
			local ok, err = pcall(function()
				local Kit = require(script.Parent.ArcadeKit) :: any
				local probe = Kit.library("Cars", "nightglass")
				local model = if probe then "nightglass" else "wraith"
				if probe then
					probe:Destroy()
				end
				local m = Kit.car({ model = model, color = "#141a33" }, 2.0, 0.9, parent)
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = false
						d.CanQuery = false
						d.CanTouch = false
					end
				end
				made = m
			end)
			if not ok then
				warn("Museum: the Nightglass:", err)
			end
			return made
		end

		local function buildNear()
			if nearModel then
				return
			end
			local m = Instance.new("Model")
			m.Name = "Museum"
			m.Parent = root
			nearModel = m
			ready = false
			-- (Its shape's pieces too: the walls, podium and dome are "far" ones.)
			showFar(false)
			local still = function()
				return nearModel == m
			end
			if not addAll(farList, m, still) or not addAll(nearList, m, still) then
				return
			end
			car = makeCar(m)
			if nearModel ~= m then
				return
			end
			ready = true
			refresh()
		end
		local function clearNear()
			if fineModel then
				forget(fineModel)
				fineModel = nil
			end
			if nearModel then
				forget(nearModel)
				nearModel = nil
			end
			ready = false
			car = nil
		end
		local function showFine(on: boolean)
			if on and not fineModel and nearModel and ready then
				local m = Instance.new("Model")
				m.Name = "Fine"
				m.Parent = nearModel
				fineModel = m
				task.spawn(addAll, fineList, m, function()
					return fineModel == m
				end)
			elseif not on and fineModel then
				forget(fineModel)
				fineModel = nil
			end
		end

		-- ---- The doors, the plates, the vault ----------------------------------------------------
		local doorOpen = false
		local vaultOpen = false
		local litShown = -1
		local function setDoor(open: boolean)
			if open == doorOpen then
				return
			end
			doorOpen = open
			-- (The west door slides along the wall, into it: +l in the block.)
			for _, part in tagged["door:west"] or {} do
				local b = base[part]
				if b then
					local goal = if open then frame:ToWorldSpace(frame:ToObjectSpace(b) + Vector3.new(0, 0, Mu.DOOR_W)) else b
					TweenService:Create(part, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = goal }):Play()
					if part.Name == "SideDoor" then
						part.CanCollide = not open
					end
				end
			end
			sfx("click")
		end
		local function setVault(open: boolean, now: boolean)
			if open == vaultOpen then
				return
			end
			vaultOpen = open
			local time = if now then 0 else 2.6
			for _, part in tagged.vaultdoor or {} do
				local b = base[part]
				if b then
					-- (Rolls along the wall toward +l, turning as it goes.)
					local rel = frame:ToObjectSpace(b)
					local goal = if open then frame:ToWorldSpace(rel + Vector3.new(0, 0, 13.5)) else b
					if time > 0 then
						TweenService:Create(part, TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = goal }):Play()
					else
						part.CFrame = goal
					end
					if part.Name == "VaultDoor" then
						part.CanCollide = not open
					end
				end
			end
			if open and not now then
				sfx("unlock")
			end
		end
		local function showPlates(n: number)
			if n == litShown then
				return
			end
			litShown = n
			local lit: { [number]: boolean } = {}
			for k = 1, math.min(n, #Mu.ORDER) do
				lit[Mu.ORDER[k]] = true
			end
			for k = 1, #Mu.PLATES do
				for _, part in tagged[`plate:{k}`] or {} do
					if part.Name == "PlateLamp" then
						part.Transparency = if lit[k] then 0.15 else 0.85
					end
				end
			end
		end

		refresh = function()
			if not ready then
				return
			end
			local s = progress()
			setVault(s >= VAULT_STEP, false)
			local n = player:GetAttribute("MuseumPlates")
			showPlates(if s >= VAULT_STEP then #Mu.ORDER elseif type(n) == "number" then n else 0)
		end
		player:GetAttributeChangedSignal("SideQuests"):Connect(refresh)
		player:GetAttributeChangedSignal("MuseumPlates"):Connect(refresh)

		-- ---- Caught -------------------------------------------------------------------------------
		local caughtNow = false
		local wokeUntil = 0
		local function caught(room: number, why: string)
			if caughtNow then
				return
			end
			caughtNow = true
			local character = player.Character
			local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local start = Mu.ROOMS[room].start
			-- (Facing on into the room: toward its end.)
			local fin = Mu.ROOMS[room].finish
			local sx, sz = Mu.toWorld(start[1], start[2])
			local fx, fz = Mu.toWorld(fin[1], fin[2])
			local y = Mu.worldY(P) + 3
			local back = CFrame.lookAt(Vector3.new(sx, y, sz), Vector3.new(fx, y, fz))
			sfx("error")
			task.spawn(function()
				local f = fade(0.2)
				task.wait(0.3)
				if character and character.Parent and rootPart then
					character:PivotTo(back)
					rootPart.AssemblyLinearVelocity = Vector3.zero
					rootPart.AssemblyAngularVelocity = Vector3.zero
				end
				toast(why)
				task.wait(0.35)
				unfade(f)
				task.wait(0.4)
				caughtNow = false
			end)
		end

		event.OnClientEvent:Connect(function(what: string, n: any)
			if what == "wrong" then
				caught(4, "🚨 Wrong plate! The alarm sends you back")
			elseif what == "lit" then
				sfx("sparkle")
				if type(n) == "number" and n >= #Mu.ORDER then
					toast("✨ All five plates! The vault door's opening")
				end
			end
		end)

		-- ---- Every frame: the movers, the player --------------------------------------------------
		local onPlate: number? = nil
		local warned = 0
		RunService.Heartbeat:Connect(function()
			if not ready then
				return
			end
			local t = workspace:GetServerTimeNow()
			-- The sweeping lasers and the turning arms.
			for k, s in Mu.SWEEPS do
				for _, part in tagged[`laser:sweep{k}`] or {} do
					part.CFrame = at(Mu.sweepA(k, t), P + 7, s.l)
				end
			end
			for k, arm in Mu.ARMS do
				local st = Mu.STONES[arm.stone]
				local th = Mu.armAngle(k, t)
				local ca, cl = st.a + math.cos(th) * arm.len / 2, st.l + math.sin(th) * arm.len / 2
				for _, part in tagged[`arm:{k}`] or {} do
					part.CFrame = at(ca, P + arm.y, cl) * CFrame.Angles(0, -th, 0)
				end
			end
			-- The stand turning, the car on it.
			local spin = (t * 0.12) % (math.pi * 2)
			local sd = Mu.STAND
			for _, part in tagged.stand or {} do
				part.CFrame = at(sd.a, P + 0.6, sd.l) * CFrame.Angles(0, spin, 0) * CFrame.Angles(0, 0, math.pi / 2)
			end
			if car then
				car:PivotTo(at(sd.a, P + 1.2, sd.l) * CFrame.Angles(0, spin, 0))
			end
			-- The sleeping guard's Zzz, bobbing (a "!" while he's woken).
			for _, part in tagged.zzz or {} do
				local b = base[part]
				if b then
					local woke = os.clock() < wokeUntil
					part.CFrame = b * CFrame.new(0, if woke then 0 else math.sin(t * 1.3) * 0.4, 0)
					local label = part:FindFirstChildWhichIsA("TextLabel", true)
					if label then
						(label :: TextLabel).Text = if woke then "!" else "Zzz"
					end
				end
			end

			-- The player.
			local character = player.Character
			local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not (rootPart and humanoid) or humanoid.Health <= 0 then
				return
			end
			local p = rootPart.Position
			local a, l = Mu.toBlock(p.X, p.Z)
			local feet = p.Y - rootPart.Size.Y / 2 - humanoid.HipHeight - Mu.STREET_Y
			local s = progress()
			-- The west door: open after dark once Old Mo's told you his riddle, or from inside.
			local wd = Mu.DOORS.west
			local nearDoor = (a - wd.a) ^ 2 + (l - wd.l) ^ 2 < 16 * 16
			local inWing = Mu.roomAt(a, l, feet) ~= nil
			setDoor((nearDoor and night() and s >= DOOR_STEP) or (inWing and nearDoor))
			if nearDoor and not doorOpen and not inWing and os.clock() > warned then
				warned = os.clock() + 12
				if s >= DOOR_STEP then
					toast("🔒 STAFF ONLY. It's locked till dark")
				elseif s >= DOOR_STEP - 1 then
					toast("🔒 STAFF ONLY. Old Mo's on the front steps after dark")
				end
			end
			if caughtNow or not inWing then
				onPlate = nil
				return
			end
			local room = Mu.roomAt(a, l, feet) :: number
			if room == 1 then
				for _, b in Mu.LOW_BEAMS do
					if math.abs(l - b.l) < 0.9 and feet < b.y + 0.1 then
						caught(1, "🚨 You tripped a laser! Back to the start of the hall")
						return
					end
				end
				for k, sw in Mu.SWEEPS do
					if math.abs(l - sw.l) < 1 and math.abs(a - Mu.sweepA(k, t)) < 1.3 and feet < 14 then
						caught(1, "🚨 A sweeping laser caught you! Back to the start of the hall")
						return
					end
				end
			elseif room == 2 then
				if feet < 0.7 and Mu.creaky(a, l) then
					wokeUntil = os.clock() + 2.5
					sfx("error")
					caught(2, "😳 CREAK! The guard woke up. Back you go")
					return
				end
			elseif room == 3 then
				if feet < -4 then
					caught(3, "🕳️ Down the drop! Back to the ledge")
					return
				end
				for k, arm in Mu.ARMS do
					local st = Mu.STONES[arm.stone]
					local th = Mu.armAngle(k, t)
					local da, dl = a - st.a, l - st.l
					local along = math.clamp(da * math.cos(th) + dl * math.sin(th), 0, arm.len)
					local ea, el = da - along * math.cos(th), dl - along * math.sin(th)
					if ea * ea + el * el < 1.2 * 1.2 and feet < arm.y + 0.1 and feet > -2 then
						caught(3, "🚨 A turning laser caught you! Back to the ledge")
						return
					end
				end
			elseif room == 4 then
				local k = if feet < 0.9 then Mu.plateAt(a, l) else nil
				if k ~= onPlate then
					onPlate = k
					if k and s == PLATES_STEP then
						event:FireServer("press", k)
					end
				end
			end
		end)
		player.CharacterAdded:Connect(function()
			caughtNow = false
		end)

		-- ---- Where the player is: what to build, the banner -------------------------------------
		local banner: any = nil
		local placeBanner = script.Parent:FindFirstChild("PlaceBanner")
		if placeBanner then
			pcall(function()
				banner = require(placeBanner :: any)
			end)
		end
		local wasInside = false
		local wait = 0
		RunService.Heartbeat:Connect(function(dt)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.4
			local character = player.Character
			local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local cam = workspace.CurrentCamera
			local p = if rootPart then rootPart.Position elseif cam then cam.CFrame.Position else nil
			if not p then
				return
			end
			local a, l = Mu.toBlock(p.X, p.Z)
			local d = math.sqrt(a * a + l * l)
			if d < Mu.NEAR then
				if not nearModel then
					task.spawn(buildNear)
				end
				showFine(d < Mu.FINE + 80)
			else
				showFine(false)
				if nearModel and d > Mu.NEAR + 120 then
					clearNear()
				end
				if not nearModel then
					showFar(d < FAR)
				end
			end
			local inside = Mu.inWing(p.X, p.Y, p.Z)
			if inside and not wasInside and banner and type(banner.show) == "function" then
				pcall(banner.show, "The Midnight Museum", "Four rooms between you and the vault", "🖼️", true)
			end
			wasInside = inside
		end)
	end)
end

return Museum
