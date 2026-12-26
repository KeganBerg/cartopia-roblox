--!strict
-- The Endless Depths on this player's screen (shared/Depths lays out each floor from the run's
-- seed, shared/DepthsLook its pieces; server/Depths keeps the run). Built on this client only:
--
--   - the cracked seal beside the Hellhound in the Hell Gate's vault (Catacombs level 4): E shows
--     its card (Popups/DepthsCards) for the Lord of the Catacombs, "Sealed" for everyone else;
--   - the floor you're on (only that one: the next is built behind the fade as you go down), its
--     traps moving on the server's clock, its puzzles, chests, urns, camp and stairs;
--   - caught by a trap or a fall: the screen drops to black and you're back at the floor's start,
--     one lantern flame gone (no dying: the Catacombs' rule);
--   - the run card at the top, the floor's light (DayNight's indoor light), sounds, the banner.
-- Phones and low graphics leave out the extra detail (pieces marked fine).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local D = require(Shared:WaitForChild("Depths")) :: any
local Look = require(Shared:WaitForChild("DepthsLook")) :: any
local Cata = require(Shared:WaitForChild("Catacombs")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Detail = require(script.Parent.Detail) :: any
local CheckpointWarp = require(script.Parent.CheckpointWarp) :: any
local CataClient = require(script.Parent.Catacombs) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Cards = require(script.Parent.Popups.DepthsCards) :: any

local Depths = {}

local BUDGET = 260 -- parts built a frame
local SPIN_NEAR = 70 -- gears this near you turn
-- A hall's wall that comes between the camera and you (fadeWalls): how far behind you the camera's
-- place is kept clear, how clear the wall goes at once (past a quarter clear, Roblox's camera stops
-- being held in by it) and in the end, and how long that takes.
local CUT_REACH, CUT_AT_ONCE, CUT_CLEAR, CUT_TIME = 15.5, 0.3, 0.88, 0.18
local SEAL_NEAR = 140 -- the seal is built this near it
local FLICKER = 0.08

local player = Players.LocalPlayer

-- Each world's light (own copies: client/Catacombs only clears the light if it's one of its own).
local LOOKS = {
	{ ambient = Color3.fromHex("#6e6150"), brightness = 0, exposure = 0, bloom = 0.5, threshold = 1.9, saturation = -0.02, contrast = 0.12, fog = Color3.fromHex("#17120c"), fogStart = 40, fogEnd = 150, specular = 0 },
	{ ambient = Color3.fromHex("#6a8a83"), brightness = 0, exposure = 0, bloom = 0.15, threshold = 1.9, saturation = -0.04, contrast = 0.12, fog = Color3.fromHex("#0e1a17"), fogStart = 50, fogEnd = 200, diffuse = 0.3, specular = 0 },
	{ ambient = Color3.fromHex("#7a7062"), brightness = 0, exposure = 0, bloom = 0.15, threshold = 1.9, saturation = -0.02, contrast = 0.14, fog = Color3.fromHex("#15110d"), fogStart = 40, fogEnd = 170, diffuse = 0.3, specular = 0 },
	{ ambient = Color3.fromHex("#7e5a4c"), brightness = 0, exposure = 0, bloom = 0.2, threshold = 1.9, saturation = -0.05, contrast = 0.14, fog = Color3.fromHex("#22100a"), fogStart = 80, fogEnd = 340, diffuse = 0.3, specular = 0 },
	{ ambient = Color3.fromHex("#2a2542"), brightness = 0, exposure = 0, bloom = 0.35, threshold = 1.7, saturation = -0.06, contrast = 0.24, fog = Color3.fromHex("#14102a"), fogStart = 50, fogEnd = 210, diffuse = 0.12, specular = 0 },
	{ ambient = Color3.fromHex("#5e6c5a"), brightness = 0, exposure = 0, bloom = 0.2, threshold = 1.9, saturation = 0.02, contrast = 0.18, fog = Color3.fromHex("#0f1a14"), fogStart = 45, fogEnd = 190, diffuse = 0.2, specular = 0 },
	{ ambient = Color3.fromHex("#a8997f"), brightness = 0, exposure = 0, bloom = 0.2, threshold = 1.9, saturation = 0, contrast = 0.12, fog = Color3.fromHex("#1a130c"), fogStart = 45, fogEnd = 200, diffuse = 0.3, specular = 0.15 },
	{ ambient = Color3.fromHex("#5a5852"), brightness = 0, exposure = 0, bloom = 0.1, threshold = 1.9, saturation = 0.02, contrast = 0.16, fog = Color3.fromHex("#07201f"), fogStart = 60, fogEnd = 240, diffuse = 0.3, specular = 0.15 },
	{ ambient = Color3.fromHex("#2a2052"), brightness = 0, exposure = 0, bloom = 0.35, threshold = 1.9, saturation = 0.18, contrast = 0.28, fog = Color3.fromHex("#0a0718"), fogStart = 160, fogEnd = 900, diffuse = 0.08, specular = 0 },
}
-- (Darkness: the light pulled right down, only your lantern.)
local DARK = { ambient = Color3.fromHex("#2a2620"), brightness = 0, exposure = -0.3, bloom = 0.3, threshold = 1.9, saturation = -0.1, contrast = 0.1, fog = Color3.fromHex("#050403"), fogStart = 10, fogEnd = 60, specular = 0 }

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
	gui.Name = "DepthsFade"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = gui
	gui.Parent = pg
	TweenService:Create(f, TweenInfo.new(time or 0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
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

local function prompt(parent: BasePart, action: string, object: string, distance: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 9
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

local function remote(): RemoteFunction?
	local folder = ReplicatedStorage:FindFirstChild("Cartopia")
	return folder and folder:FindFirstChild("Depths") :: RemoteFunction?
end

local function ask(op: string, arg: any?): { [string]: any }
	local r = remote()
	if not r then
		return { ok = false, why = "closed" }
	end
	local ok, res = pcall((r :: RemoteFunction).InvokeServer, r, op, arg)
	if not ok or type(res) ~= "table" then
		return { ok = false, why = "error" }
	end
	return res
end
Depths.ask = ask
-- (Set as it starts.)
Depths.toSeal = function() end

local WHY = {
	far = "Get a little closer",
	locked = "Sealed. Only the Lord of the Catacombs may descend.",
	inrun = "You're already down there",
	full = "The Depths are busy on this server: try again in a moment",
	fast = "Not so fast! The stair is still settling",
	busy = "Try again in a moment",
	opened = "Already opened",
	slow = "Too slow for the bonus chest this time",
	error = "Try again in a moment",
	closed = "The Depths aren't open yet",
}
local function why(res: { [string]: any }): string
	return WHY[res.why or ""] or "Try again in a moment"
end

-- ---------------------------------------------------------------------------------------------

function Depths.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local low = Detail.low()
		local make = CataClient.make
		while not make do
			task.wait(0.5)
			make = CataClient.make
		end

		-- -----------------------------------------------------------------------------------
		-- The seal in the vault.

		-- The way back to it from the Warp menu (the server's put you on foot already).
		Depths.toSeal = function()
			-- (The walking view and the character out of the car a moment first.)
			for _ = 1, 20 do
				local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if player:GetAttribute("Driving") ~= true and h and not h.SeatPart then
					break
				end
				task.wait(0.1)
			end
			CataClient.move(D.VAULT_BACK, 4, nil)
		end

		local seal: Model? = nil
		-- The Deepest Floor board's words, fresh every minute while you're by it.
		local boardRoot: Frame? = nil
		local boardAt = -math.huge
		local function boardWords()
			local root = boardRoot
			if not root or os.clock() - boardAt < 60 then
				return
			end
			boardAt = os.clock()
			task.spawn(function()
				local got = ask("board")
				if got.ok and root.Parent then
					Cards.board(root, got)
				end
			end)
		end
		local unlocked: boolean? = nil
		local function sealGlow()
			if not seal then
				return
			end
			for _, part in (seal :: Model):GetDescendants() do
				if part:IsA("BasePart") and part:GetAttribute("Tag") == "dseal" then
					part.Color = Color3.fromHex(if unlocked then "#ff6a2a" else "#1a1410")
					part.Material = if unlocked then Enum.Material.Neon else Enum.Material.SmoothPlastic
				end
			end
		end
		local function buildSeal()
			local m = Instance.new("Model")
			m.Name = "DepthsSeal"
			for _, p in Look.seal() do
				if p.fine and low then
					continue
				end
				local part = make(p)
				part.Parent = m
				if p.n == "BoardFace" then
					local g = Instance.new("SurfaceGui")
					g.Name = "DeepestFloor"
					g.Face = Enum.NormalId.Back
					g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
					g.CanvasSize = Vector2.new(Cards.BOARD_W, Cards.BOARD_H)
					g.LightInfluence = 0.15
					g.Adornee = part
					local r = Instance.new("Frame")
					r.Name = "Root"
					r.BackgroundTransparency = 1
					r.Size = UDim2.fromScale(1, 1)
					r.Parent = g
					g.Parent = part
					boardRoot = r
					boardAt = -math.huge
					Cards.board(r, {})
				end
			end
			local s = D.SEAL
			local a = anchor(m, "SealPrompt", s.x, s.y + 1.5, s.z)
			local pr = prompt(a, "Open the seal", "The Endless Depths", 8)
			pr.Triggered:Connect(function()
				if player:GetAttribute("DepthsRun") then
					return
				end
				local info = ask("info")
				if info.unlocked == nil then
					Cards.toast(why(info))
					return
				end
				unlocked = info.unlocked
				sealGlow()
				if not info.unlocked then
					sfx("error")
					Cards.toast(WHY.locked)
					return
				end
				Cards.descend(info, function(fromCamp: boolean)
					local res = ask("descend", fromCamp)
					if not res.ok then
						Cards.toast(why(res))
					end
				end)
			end)
			m.Parent = workspace
			seal = m
			task.spawn(function()
				if unlocked == nil then
					local info = ask("info")
					unlocked = info.unlocked
				end
				sealGlow()
			end)
		end

		-- -----------------------------------------------------------------------------------
		-- The floor.

		local run: { id: number, seed: number, lane: number, floor: number, flames: number }? = nil
		local fl: any = nil
		local model: Model? = nil
		local tagged: { [string]: { BasePart } } = {}
		local base: { [BasePart]: CFrame } = {}
		local state: { [string]: any } = {}
		local floorAt = 0 -- server time the floor began (this client's)
		local ready = false -- the floor's built, its traps may run
		local arrived = false -- stood in the start room since getting there (nothing can catch you before)
		local busy = false -- moving between floors, or caught
		local greetedWorld: { [string]: boolean } = {}
		local puzzles: { [string]: any } = {}
		local opened: { [string]: boolean } = {}

		local function remember(part: BasePart)
			local tag = part:GetAttribute("Tag")
			if type(tag) == "string" then
				tagged[tag] = tagged[tag] or {}
				table.insert(tagged[tag], part)
				base[part] = part.CFrame
			end
		end

		-- A narrow hall's walls (a piece's `cut`: which wall it's part of). Roblox's camera would jump
		-- up against you wherever a wall stands behind it, which in a hall 12 studs wide is at every
		-- turn. So a wall between the camera and you fades, with all that hangs on it, and comes
		-- back once it's out of the way (you can never walk through it).
		local walls: { [string]: { any } } = {}
		local wallOf: { [Instance]: string } = {}
		local faded: { [string]: number } = {}
		local cutParams = RaycastParams.new()
		cutParams.FilterType = Enum.RaycastFilterType.Include
		local function addCut(part: BasePart, key: string)
			local list = walls[key]
			if not list then
				list = {}
				walls[key] = list
			end
			table.insert(list, part)
			wallOf[part] = key
			for _, d in part:GetChildren() do
				if d:IsA("Decal") or d:IsA("ParticleEmitter") then
					table.insert(list, d)
				end
			end
		end
		local function fadeWalls(dt: number)
			local cam = workspace.CurrentCamera
			local character = player.Character
			local head = character and character:FindFirstChild("Head") :: BasePart?
			local want: { [string]: boolean } = {}
			if model and head and cam and cam.CameraType == Enum.CameraType.Custom then
				cutParams.FilterDescendantsInstances = { model :: Instance }
				local at = head.Position
				local cf = cam.CFrame
				-- (How far back it means to stand: at least its usual place, as a wall may be holding
				-- it in just now.)
				local back = -cf.LookVector * math.max(CUT_REACH, (cf.Position - at).Magnitude)
				-- (Wide of the camera too, so a wall is clear before a turn brings it in the way.)
				for _, side in { 0, -1.6, 1.6, -4.5, 4.5 } do
					local from, to = at, at + back + cf.RightVector * side
					for _ = 1, 4 do
						local hit = workspace:Raycast(from, to - from, cutParams)
						if not hit then
							break
						end
						local key = wallOf[hit.Instance]
						if not key then
							break
						end
						want[key] = true
						-- (On from just behind that face: the wall's 2 studs thick.)
						from = hit.Position + back.Unit * 0.1
						if (to - from):Dot(back) <= 0 then
							break
						end
					end
				end
			end
			for key in want do
				faded[key] = faded[key] or 0
			end
			for key, v in faded do
				local goal = if want[key] then CUT_CLEAR else 0
				local step = dt / CUT_TIME * CUT_CLEAR
				local n = if v < goal then math.min(goal, math.max(v + step, CUT_AT_ONCE)) else math.max(goal, v - step)
				if n ~= v or n == 0 then
					for _, part in walls[key] or {} do
						part.LocalTransparencyModifier = n
					end
				end
				faded[key] = if n == 0 and goal == 0 then nil else n
			end
		end

		-- Gears and clock hands (a piece's `spin`): one entry for each wheel, its turning parts
		-- and where they started.
		local wheels: { any } = {}
		local wheelOf: { [any]: any } = {}
		local function addSpin(part: BasePart, s: any)
			local g = wheelOf[s]
			if not g then
				g = { at = CFrame.new(s.x, s.y, s.z), axis = Vector3.new(s.ax, s.ay, s.az), rate = s.rate, parts = {}, from = {} }
				wheelOf[s] = g
				table.insert(wheels, g)
			end
			table.insert(g.parts, part)
			table.insert(g.from, g.at:Inverse() * part.CFrame)
		end
		-- Turn the wheels near you, all in one move.
		local function turnWheels(t: number, from: Vector3)
			local parts: { BasePart }, cfs: { CFrame } = {}, {}
			for _, g in wheels do
				if (g.at.Position - from).Magnitude < SPIN_NEAR then
					local cf = g.at * CFrame.fromAxisAngle(g.axis, g.rate * t % (2 * math.pi))
					for k, part in g.parts do
						table.insert(parts, part)
						table.insert(cfs, cf * g.from[k])
					end
				end
			end
			if #parts > 0 then
				workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end

		local function clearFloor()
			table.clear(wheels)
			table.clear(wheelOf)
			table.clear(walls)
			table.clear(wallOf)
			table.clear(faded)
			if model then
				(model :: Model):Destroy()
				model = nil
			end
			table.clear(tagged)
			table.clear(base)
			table.clear(puzzles)
			table.clear(opened)
			fl = nil
			ready, arrived = false, false
			-- (Lights gone with their parts: out of the shared flicker list.)
			local fl2 = CataClient.flickers
			if fl2 then
				for i = #fl2, 1, -1 do
					if fl2[i].light.Parent == nil then
						table.remove(fl2, i)
					end
				end
			end
		end

		local function setParts(tag: string, f: (part: BasePart, b: CFrame) -> ())
			for _, part in tagged[tag] or {} do
				f(part, base[part])
			end
		end

		-- A puzzle solved: its gate goes up.
		local function openGate(pz: any)
			local st = puzzles[pz.id]
			if not st or st.solved then
				return
			end
			st.solved = true
			for _, gt in fl.gates do
				if gt.room == pz.room then
					local tag = `dgate:{gt.id}`
					for _, part in tagged[tag] or {} do
						part.CanCollide = false
						TweenService:Create(part, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = base[part] + Vector3.new(0, D.DOOR_H - 0.6, 0) }):Play()
					end
				end
			end
			pcall(function()
				Sfx.play("unlock", { volume = 0.4 })
			end)
		end
		local function solved(pz: any)
			if puzzles[pz.id] and not puzzles[pz.id].solved then
				openGate(pz)
				Cards.toast("The gate opens!")
				task.spawn(ask, "solve", pz.id)
			end
		end

		-- The puzzles' prompts and states.
		local function setupPuzzle(pz: any)
			local st: { [string]: any } = { solved = false }
			puzzles[pz.id] = st
			local m = model :: Model
			if pz.kind == "levers" then
				st.pulled = {}
				local function setLever(id: number, down: boolean)
					local tag = `dlever:{pz.id}:{id}`
					for _, part in tagged[tag] or {} do
						local b = base[part]
						-- (Swung down about its pivot at the slot's foot.)
						local lv = pz.levers[id]
						local pivot = CFrame.new(lv.x, D.Y + 2.8, lv.z) * CFrame.Angles(0, lv.yaw, 0)
						part.CFrame = if down then pivot * CFrame.Angles(-1.2, 0, 0) * (pivot:Inverse() * b) else b
					end
				end
				for _, lv in pz.levers do
					local a = anchor(m, "Lever", lv.x, D.Y + 3.5, lv.z)
					local pr = prompt(a, "Pull", "Lever", 8)
					pr.Triggered:Connect(function()
						if st.solved or table.find(st.pulled, lv.id) then
							return
						end
						table.insert(st.pulled, lv.id)
						setLever(lv.id, true)
						sfx("click")
						local k = #st.pulled
						if pz.order[k] ~= lv.id then
							task.wait(0.5)
							sfx("error")
							Cards.toast("Wrong order! The levers spring back")
							for _, id in st.pulled do
								setLever(id, false)
							end
							st.pulled = {}
						elseif k == #pz.order then
							solved(pz)
						end
					end)
				end
			elseif pz.kind == "braziers" then
				st.lit = table.clone(pz.start)
				local function show()
					for q in pz.braziers do
						local on = st.lit[q]
						for _, part in tagged[`dbraz:{pz.id}:{q}`] or {} do
							if part.Name == "BrazierFire" or part.Name == "FlameHeart" then
								part.Transparency = if on then (if part.Name == "FlameHeart" then 0.45 else 1) else 1
								for _, e in part:GetChildren() do
									if e:IsA("ParticleEmitter") then
										e.Enabled = on
									elseif e:IsA("Light") then
										e.Enabled = on
									end
								end
							elseif part.Name == "Coal" then
								part.Material = if on and part.Color.R > 0.5 then Enum.Material.Neon else Enum.Material.Slate
							end
						end
					end
				end
				show()
				for q, bz in pz.braziers do
					local a = anchor(m, "Brazier", bz.x, D.Y + 3, bz.z)
					local pr = prompt(a, if st.lit[q] then "Put out" else "Light", "Brazier", 7)
					pr.Triggered:Connect(function()
						if st.solved then
							return
						end
						st.lit = D.flipBrazier(pz, st.lit, q)
						show()
						sfx("click")
						for k, other in m:GetChildren() do
							local _ = k
							if other.Name == "Brazier" then
								local pp = other:FindFirstChildOfClass("ProximityPrompt")
								local ox = (other :: BasePart).Position
								for q2, b2 in pz.braziers do
									if math.abs(ox.X - b2.x) < 0.1 and math.abs(ox.Z - b2.z) < 0.1 and pp then
										pp.ActionText = if st.lit[q2] then "Put out" else "Light"
									end
								end
							end
						end
						if D.solved(pz, st.lit) then
							solved(pz)
						end
					end)
				end
			elseif pz.kind == "statues" then
				st.facing = table.clone(pz.start)
				local function show(q: number)
					local s = pz.statues[q]
					local turn = -(st.facing[q] - pz.start[q]) * math.pi / 2
					local pivot = CFrame.new(s.x, D.Y, s.z)
					for _, part in tagged[`dstatue:{pz.id}:{q}`] or {} do
						local goal = pivot * CFrame.Angles(0, turn, 0) * (pivot:Inverse() * base[part])
						TweenService:Create(part, TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = goal }):Play()
					end
				end
				for q, s in pz.statues do
					local a = anchor(m, "Statue", s.x, D.Y + 3, s.z)
					local pr = prompt(a, "Turn", "Statue", 7)
					pr.Triggered:Connect(function()
						if st.solved then
							return
						end
						st.facing = D.turnStatue(pz, st.facing, q)
						show(q)
						if pz.linked and q < #pz.statues then
							show(q + 1)
						end
						pcall(function()
							Sfx.play("step", { volume = 0.5, speed = 0.6 })
						end)
						if D.solved(pz, st.facing) then
							task.wait(0.4)
							solved(pz)
						end
					end)
				end
			elseif pz.kind == "block" then
				st.at = table.clone(pz.block)
				local blocked: { [number]: boolean } = {}
				for _, c in pz.pillars do
					blocked[c[1] * 10 + c[2]] = true
				end
				local bx, bz = D.blockTile(pz, pz.block[1], pz.block[2])
				local a = anchor(m, "BlockPrompt", bx, D.Y + 2.5, bz)
				local pr = prompt(a, "Push", "Stone block", 6)
				pr.Triggered:Connect(function()
					if st.solved or st.moving then
						return
					end
					local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if not root then
						return
					end
					local cx, cz = D.blockTile(pz, st.at[1], st.at[2])
					local dx, dz = cx - root.Position.X, cz - root.Position.Z
					local si, sj = 0, 0
					if math.abs(dx) > math.abs(dz) then
						si = if dx > 0 then 1 else -1
					else
						sj = if dz > 0 then 1 else -1
					end
					local ni, nj = st.at[1] + si, st.at[2] + sj
					if ni < 1 or nj < 1 or ni > pz.size or nj > pz.size or blocked[ni * 10 + nj] then
						sfx("error")
						Cards.toast("It won't go that way")
						return
					end
					st.moving = true
					st.at = { ni, nj }
					local tx, tz = D.blockTile(pz, ni, nj)
					local ox, oz = D.blockTile(pz, pz.block[1], pz.block[2])
					for _, part in tagged[`dblock:{pz.id}`] or {} do
						TweenService:Create(part, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = base[part] + Vector3.new(tx - ox, 0, tz - oz) }):Play()
					end
					TweenService:Create(a, TweenInfo.new(0.45), { CFrame = CFrame.new(tx, D.Y + 2.5, tz) }):Play()
					pcall(function()
						Sfx.play("step", { volume = 0.6, speed = 0.5 })
					end)
					task.wait(0.5)
					st.moving = false
					if D.solved(pz, st.at) then
						solved(pz)
					end
				end)
			elseif pz.kind == "tiles" then
				st.step = {}
				st.shown = false
				st.playing = false
				local function lightTile(k: number, colour: string?)
					for _, part in tagged[`dtile:{pz.id}:{k}`] or {} do
						if part.Name == "TileRune" then
							part.Color = Color3.fromHex(colour or "#3a3428")
							part.Material = if colour then Enum.Material.Neon else Enum.Material.SmoothPlastic
						end
					end
				end
				st.light = lightTile
				st.play = function()
					if st.playing or st.solved then
						return
					end
					st.playing = true
					st.step = {}
					task.wait(0.6)
					for _, k in pz.seq do
						if not puzzles[pz.id] then
							return
						end
						lightTile(k, "#9fe6ff")
						pcall(function()
							Sfx.play("click", { volume = 0.4, speed = 1.2 })
						end)
						task.wait(0.55)
						lightTile(k, nil)
						task.wait(0.2)
					end
					st.playing = false
					st.shown = true
					Cards.toast("Now step on the tiles in the same order")
				end
			end
		end

		-- The things you walk up to: the stair down, chests, urns, the camp and the way up.
		local function setupPrompts()
			local m = model :: Model
			local e = fl.exitSpot
			local a = anchor(m, "Stair", e.x, D.Y + 2.5, e.z)
			local pr = prompt(a, "Go down", `Floor {fl.n + 1}`, 9)
			pr.Triggered:Connect(function()
				if busy then
					return
				end
				local res = ask("floor")
				if not res.ok then
					Cards.toast(why(res))
				end
			end)
			for _, c in fl.chests do
				local ca = anchor(m, "Chest", c.x, D.Y + 2.5, c.z)
				local cp = prompt(ca, "Open", D.TIER[c.tier].name, 8)
				cp.Triggered:Connect(function()
					if opened[c.id] then
						return
					end
					local res = ask("chest", c.id)
					if not res.ok then
						Cards.toast(why(res))
						if res.why == "opened" then
							opened[c.id] = true
							cp.Enabled = false
						end
						return
					end
					opened[c.id] = true
					cp.Enabled = false
					-- The lid swings back on its hinge.
					for _, part in tagged[`dchest:{c.id}`] or {} do
						local hinge = CFrame.new(c.x, D.Y + 2.1, c.z) * CFrame.Angles(0, c.yaw, 0) * CFrame.new(0, 0, -0.9)
						TweenService:Create(part, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = hinge * CFrame.Angles(-1.2, 0, 0) * (hinge:Inverse() * base[part]) }):Play()
					end
					pcall(function()
						Sfx.play("unlock", { volume = 0.4 })
					end)
					Cards.loot(res.loot)
				end)
			end
			for _, u in fl.urns do
				local ua = anchor(m, "Urn", u.x, D.Y + 1.5, u.z)
				local up = prompt(ua, "Break", "Urn", 7)
				up.Triggered:Connect(function()
					if opened[u.id] then
						return
					end
					local res = ask("urn", u.id)
					if not res.ok then
						Cards.toast(why(res))
						return
					end
					opened[u.id] = true
					up.Enabled = false
					for _, part in tagged[`durn:{u.id}`] or {} do
						part.CanCollide = false
						TweenService:Create(part, TweenInfo.new(0.3), { Transparency = 1, CFrame = base[part] * CFrame.new(0, -0.6, 0) }):Play()
					end
					pcall(function()
						Sfx.play("coin", { volume = 0.35 })
					end)
					Cards.toast(`💰 +{Cards.fmt(res.coins or 0)}`)
				end)
			end
			if fl.campSpot then
				local c = fl.campSpot
				local ca = anchor(m, "Camp", c.x, D.Y + 2, c.z)
				local cp = prompt(ca, "Rest", "Camp fire", 10)
				cp.Triggered:Connect(function()
					local res = ask("camp")
					if not res.ok then
						Cards.toast(why(res))
						return
					end
					if res.rested then
						Cards.toast(`🔥 A flame back! Camp saved: your next run can start at floor {fl.n + 1}`)
					else
						Cards.toast(`Camp saved: your next run can start at floor {fl.n + 1}`)
					end
				end)
				local lv = fl.leaveSpot
				local la = anchor(m, "WayUp", lv.x, D.Y + 2.5, lv.z)
				local lp = prompt(la, "Climb up", "Back to the vault", 8)
				lp.Triggered:Connect(function()
					task.spawn(ask, "leave")
				end)
			end
		end

		local function build(n: number): boolean
			clearFloor()
			local r = run
			if not r then
				return false
			end
			fl = D.floor(r.seed, n, r.lane)
			local m = Instance.new("Model")
			m.Name = "DepthsFloor"
			model = m
			local pieces = Look.pieces(fl)
			local count = 0
			for _, p in pieces do
				if model ~= m then
					return false
				end
				if p.fine and low then
					continue
				end
				local part = make(p)
				remember(part)
				if p.spin then
					addSpin(part, p.spin)
				end
				if p.cut then
					addCut(part, p.cut)
				end
				part.Parent = m
				count += 1
				if count % BUDGET == 0 then
					task.wait()
				end
			end
			m.Parent = workspace
			-- Jets and spouts off until their beat; crumbling stones remember their places.
			for _, pz in fl.puzzles do
				setupPuzzle(pz)
			end
			setupPrompts()
			table.clear(state)
			state.flood = {}
			state.crumble = {}
			floorAt = workspace:GetServerTimeNow()
			ready = true
			return true
		end

		local function spawnCF(): CFrame
			local s = fl.spawn
			return CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0)
		end

		local function setLight()
			if not fl then
				return
			end
			DayNight.setIndoor(if fl.twist == "darkness" then DARK else LOOKS[fl.theme.id])
		end

		-- The player's own lantern on a Darkness floor (a soft light that follows them).
		local lantern: PointLight? = nil
		local function setLantern(on: boolean)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if on and root then
				if not lantern or lantern.Parent ~= root then
					local l = Instance.new("PointLight")
					l.Name = "DepthsLantern"
					l.Color = Color3.fromHex("#ffc46b")
					l.Range = 22
					l.Brightness = 1.4
					l.Shadows = false
					l.Parent = root
					lantern = l
				end
			elseif lantern then
				lantern:Destroy()
				lantern = nil
			end
		end

		local function cardNow()
			local r = run
			if not r or not fl then
				return
			end
			Cards.run(r.floor, r.flames, fl.theme.name .. (if fl.twist then `: {D.TWISTS[fl.twist].name}` else ""), function()
				task.spawn(ask, "leave")
			end)
		end

		-- Down to floor n (or into the run at it): fade, build behind the black, stand at the start.
		local function goTo(n: number, first: boolean)
			if busy then
				return
			end
			busy = true
			local f = fade(0.35)
			task.wait(0.4)
			player:SetAttribute("InDepths", true)
			player:SetAttribute("ExploringDepths", true)
			if build(n) then
				setLight()
				setLantern(fl.twist == "darkness")
				local character = player.Character
				if character then
					CheckpointWarp.place(character, spawnCF(), nil, 4)
				end
			end
			task.wait(0.15)
			unfade(f)
			cardNow()
			busy = false
			if not fl then
				return
			end
			local key = fl.theme.key
			pcall(function()
				local PlaceBanner = (require :: any)(script.Parent.PlaceBanner)
				if first then
					PlaceBanner.show(D.NAME, `Floor {n}: {fl.theme.name}`, "🔥", false)
				elseif not greetedWorld[key] then
					PlaceBanner.show(fl.theme.name, `Floor {n}`, "🔥", false)
				end
			end)
			greetedWorld[key] = true
			if fl.twist then
				task.delay(1.5, function()
					Cards.toast(`{D.TWISTS[fl.twist].name}! {D.TWISTS[fl.twist].say}`)
				end)
			end
			if fl.guardian and fl.chase then
				task.delay(if fl.twist then 5 else 1.5, function()
					Cards.toast(`Floor {n}: guardian floor. Something waits in the long hall...`)
				end)
			end
		end

		-- Out of the Depths, back to the vault.
		local function leave()
			busy = true
			setLantern(false)
			Cards.hideRun()
			player:SetAttribute("InDepths", nil)
			player:SetAttribute("ExploringDepths", nil)
			if table.find(LOOKS, DayNight.indoor) or DayNight.indoor == DARK then
				DayNight.setIndoor(nil)
			end
			if CataClient.move then
				CataClient.move(D.VAULT_BACK, 4, nil)
			else
				local character = player.Character
				local v = D.VAULT_BACK
				if character then
					CheckpointWarp.place(character, CFrame.new(v.x, v.y, v.z) * CFrame.Angles(0, v.yaw, 0), nil, 4)
				end
			end
			-- (Only now, with you back up: taken down first, you dropped through it.)
			clearFloor()
			busy = false
		end

		local function parse(v: any): any
			if type(v) ~= "string" then
				return nil
			end
			local a, b, c, d, e = string.match(v, "^(%d+):(%d+):(%d+):(%d+):(%-?%d+)$")
			if not a then
				return nil
			end
			return { id = tonumber(a), seed = tonumber(b), lane = tonumber(c), floor = tonumber(d), flames = tonumber(e) }
		end

		local function onRun()
			local nr = parse(player:GetAttribute("DepthsRun"))
			local old = run
			if not nr then
				if old then
					run = nil
					task.spawn(leave)
				end
				return
			end
			run = nr
			if not old or old.id ~= nr.id then
				task.spawn(goTo, nr.floor, true)
			elseif old.floor ~= nr.floor then
				task.spawn(goTo, nr.floor, false)
			else
				cardNow()
			end
		end
		player:GetAttributeChangedSignal("DepthsRun"):Connect(onRun)
		onRun()

		-- Events from the server: a friend solved a puzzle, the floor's coins, the run's end.
		task.spawn(function()
			local folder = ReplicatedStorage:WaitForChild("Cartopia")
			local ev = folder:WaitForChild("DepthsEvent", math.huge) :: RemoteEvent
			ev.OnClientEvent:Connect(function(msg: any)
				if type(msg) ~= "table" then
					return
				end
				if msg.kind == "solved" and fl and run and msg.floor == run.floor then
					for _, pz in fl.puzzles do
						if pz.id == msg.id then
							openGate(pz)
							Cards.toast("A friend opened the gate!")
						end
					end
				elseif msg.kind == "down" then
					if (msg.coins or 0) > 0 then
						Cards.toast(`Floor {msg.cleared} cleared! 💰 +{Cards.fmt(msg.coins)}`)
					end
					pcall(function()
						Sfx.play("coin", { volume = 0.4 })
					end)
				elseif msg.kind == "milestone" then
					Cards.milestone(msg.floor)
				elseif msg.kind == "week" then
					Cards.week(msg.place, msg.gems, msg.floor)
				elseif msg.kind == "over" then
					local info = ask("info")
					Cards.over(msg.floor or 1, msg.why or "left", info.best)
				end
			end)
		end)

		-- Back at the floor's start after a Roblox reset.
		player.CharacterAdded:Connect(function(character: Model)
			if run and fl then
				task.wait(0.5)
				CheckpointWarp.place(character, spawnCF(), nil, 4)
				setLantern(fl.twist == "darkness")
			end
		end)

		-- Caught: one flame gone, back to the floor's start.
		local function caught(reason: string)
			if busy then
				return
			end
			busy = true
			arrived = false
			sfx("error")
			task.spawn(function()
				local f = fade(0.2)
				local res = ask("caught", reason)
				task.wait(0.25)
				-- (Fresh: the flood drained, the guardian back in its lair, the stones back.)
				state.flood = {}
				state.chase = nil
				for tag, c in state.crumble do
					for _, part in tagged[tag] or {} do
						part.CFrame = base[part]
						part.Transparency = 0
						if part.Name == "Stone" then
							part.CanCollide = true
						end
					end
					local _ = c
				end
				state.crumble = {}
				if not res.over and fl then
					local character = player.Character
					if character then
						CheckpointWarp.place(character, spawnCF(), nil, 4)
					end
					local left = res.flames or 0
					Cards.toast(`{D.CAUGHT[reason] or "Caught!"} {left} {if left == 1 then "flame" else "flames"} left`)
				end
				task.wait(0.3)
				unfade(f)
				busy = false
			end)
		end

		-- -----------------------------------------------------------------------------------
		-- Every frame: the traps on the server's clock, crumbling stones, the flood, the guardian,
		-- the tiles, being caught.

		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Include
		local clock, flickerWait = 0, 0
		local odd = false
		local lastRoom: any = nil
		local nearSeal = 0
		-- (Just before the camera moves, so a wall that has faded no longer holds it in.)
		RunService:BindToRenderStep("DepthsWalls", Enum.RenderPriority.Camera.Value - 1, function(dt: number)
			if next(walls) ~= nil then
				fadeWalls(dt)
			end
		end)
		RunService.Heartbeat:Connect(function(dt)
			clock += dt
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			-- The seal, near the vault.
			nearSeal -= dt
			if nearSeal <= 0 then
				nearSeal = 0.5
				local s = D.SEAL
				local p = if root then root.Position else nil
				local near = p ~= nil and not fl and (p.X - s.x) ^ 2 + (p.Z - s.z) ^ 2 < SEAL_NEAR * SEAL_NEAR and math.abs(p.Y - s.y) < 40
				if near and not seal then
					buildSeal()
				elseif not near and seal then
					(seal :: Model):Destroy()
					seal = nil
					boardRoot = nil
				elseif near then
					boardWords()
				end
			end
			if not fl or not ready or not model or not root or not humanoid then
				return
			end
			local t = workspace:GetServerTimeNow()
			-- Flames waver.
			flickerWait -= dt
			if flickerWait <= 0 then
				flickerWait = if low then 0.25 else FLICKER
				for _, f in CataClient.flickers or {} do
					if f.light.Parent then
						f.light.Brightness = f.base * (0.85 + math.noise(clock * 3, f.seed) * 0.3)
					end
				end
			end
			-- (Every frame; on phones every other one, and only the nearest.)
			odd = not odd
			if #wheels > 0 and (odd or not low) then
				turnWheels(clock, root.Position)
			end
			for _, sp in fl.spikes do
				local lift = D.spikeLift(fl, sp, t) * 2.2
				setParts(`dspike:{sp.id}`, function(part, b)
					part.CFrame = b + Vector3.new(0, lift, 0)
				end)
			end
			for _, bl in fl.blades do
				local a = D.swingAngle(bl, t)
				local pivot = CFrame.new(bl.x, bl.y, bl.z)
				local rot = if bl.axis == "x" then CFrame.Angles(0, 0, a) else CFrame.Angles(a, 0, 0)
				setParts(`dblade:{bl.id}`, function(part, b)
					part.CFrame = pivot * rot * (pivot:Inverse() * b)
				end)
			end
			for _, j in fl.jets do
				local on = D.jetSize(fl, j, t) > 0.3
				setParts(`djet:{j.id}`, function(part)
					for _, e in part:GetChildren() do
						if e:IsA("ParticleEmitter") or e:IsA("Light") then
							e.Enabled = on
						end
					end
				end)
			end
			for _, d in fl.drops do
				local h = D.dropHeight(fl, d, t)
				local u = D.dropAt(fl, d, t)
				setParts(`drock:{d.id}`, function(part, b)
					if h then
						part.Transparency = 0
						part.CFrame = b + Vector3.new(0, math.min(h, D.H - 3), 0)
					else
						part.Transparency = 1
					end
				end)
				local shade = if u > 0.55 and u < 0.95 then math.clamp((u - 0.55) / 0.22, 0, 1) else 0
				setParts(`dshadow:{d.id}`, function(part)
					part.Transparency = 1 - shade * 0.55
				end)
			end
			for _, g in fl.guards do
				local gx, gz, gyaw = D.guardAt(g, t)
				local from = CFrame.new(g.path[1][1], D.Y, g.path[1][2])
				local to = CFrame.new(gx, D.Y + math.abs(math.sin(t * 5)) * 0.12, gz) * CFrame.Angles(0, gyaw + math.pi, 0)
				setParts(`dguard:{g.id}`, function(part, b)
					part.CFrame = to * (from:Inverse() * b)
				end)
			end
			local p = root.Position
			local feet = p.Y - root.Size.Y / 2 - humanoid.HipHeight
			local rm = D.roomAt(fl, p.X, p.Z)
			-- Into a room: a flood starts rising, the guardian wakes, the tiles wait.
			if rm ~= lastRoom then
				lastRoom = rm
				if rm then
					for _, fd in fl.floods do
						if fd.room == rm.id and not state.flood[rm.id] then
							state.flood[rm.id] = t
							Cards.toast("The water's rising! Get across!")
							setParts(`dspout:{fd.id}`, function(part)
								for _, e in part:GetChildren() do
									if e:IsA("ParticleEmitter") then
										e.Enabled = true
									end
								end
							end)
						end
					end
					local pz = rm.puzzle
					if pz and D.HINTS[pz.kind] and puzzles[pz.id] and not puzzles[pz.id].solved and not state[`hint:{pz.id}`] then
						state[`hint:{pz.id}`] = true
						Cards.toast((string.gsub(D.HINTS[pz.kind], "%%n", tostring(if pz.levers then #pz.levers else 0))))
					end
					if fl.chase and fl.chase.room == rm.id and not state.chase then
						state.chase = t
						local gd = D.GUARDIANS[fl.chase.who]
						Cards.toast(gd.say)
						pcall(function()
							Sfx.play("boost", { volume = 0.3, speed = 0.6 })
						end)
					end
				end
			end
			for _, fd in fl.floods do
				local since = state.flood[fd.room]
				local level = D.waterLevel(fd, if since then t - since else nil)
				setParts(`dflood:{fd.id}`, function(part, b)
					part.CFrame = CFrame.new(b.Position.X, level - 3, b.Position.Z)
				end)
			end
			local ch = fl.chase
			if ch then
				local front = D.chaseFront(ch, if state.chase then t - state.chase else nil)
				local shift = if front then (front - ch.from) else 0
				local v = if ch.alongX then Vector3.new(shift, 0, 0) else Vector3.new(0, 0, shift)
				setParts("dchase", function(part, b)
					part.CFrame = b + v + Vector3.new(0, if front and part.Name == "Colossus" then math.abs(math.sin(t * 3)) * 0.4 else 0, 0)
				end)
			end
			-- Standing on a crumbling stone: it shakes, then drops away, and comes back later.
			if model then
				rayParams.FilterDescendantsInstances = { model }
				local hit = workspace:Raycast(p, Vector3.new(0, -6, 0), rayParams)
				local tag = hit and hit.Instance:GetAttribute("Tag")
				if type(tag) == "string" and string.sub(tag, 1, 8) == "crumble:" and not state.crumble[tag] then
					state.crumble[tag] = t
				end
			end
			for tag, t0 in state.crumble do
				local age = t - t0
				for _, part in tagged[tag] or {} do
					local b = base[part]
					if age < 0.5 then
						part.CFrame = b * CFrame.new(math.sin(age * 60) * 0.06, 0, math.cos(age * 50) * 0.06)
					elseif age < 5 then
						if part.Name == "Stone" then
							part.CanCollide = false
						end
						local dropBy = math.min(30, (age - 0.5) ^ 2 * 30)
						part.CFrame = b - Vector3.new(0, dropBy, 0)
						part.Transparency = math.clamp((age - 1.5) / 1, 0, 1)
					else
						part.CFrame = b
						part.Transparency = 0
						if part.Name == "Stone" then
							part.CanCollide = true
						end
					end
				end
				if age >= 5 then
					state.crumble[tag] = nil
				end
			end
			-- The memory tiles: the plate plays the order, then each step counts.
			if rm and rm.puzzle and rm.puzzle.kind == "tiles" then
				local pz = rm.puzzle
				local st = puzzles[pz.id]
				if st and not st.solved and not st.playing then
					local pl = pz.plate
					if (p.X - pl.x) ^ 2 + (p.Z - pl.z) ^ 2 < 2.2 ^ 2 then
						if not st.onPlate then
							st.onPlate = true
							task.spawn(st.play)
						end
					else
						st.onPlate = false
					end
					if st.shown then
						local on = nil
						for k, tl in pz.tiles do
							if math.abs(p.X - tl.x) < pz.tile / 2 and math.abs(p.Z - tl.z) < pz.tile / 2 then
								on = k
							end
						end
						if on and on ~= st.lastTile then
							st.lastTile = on
							table.insert(st.step, on)
							local k = #st.step
							if pz.seq[k] ~= on then
								st.light(on, "#ff5a4a")
								sfx("error")
								Cards.toast("Wrong tile! Stand on the plate to see it again")
								st.step = {}
								st.shown = false
								task.delay(0.6, function()
									st.light(on, nil)
								end)
							else
								st.light(on, "#7cf29c")
								pcall(function()
									Sfx.play("click", { volume = 0.4, speed = 1.4 })
								end)
								task.delay(0.5, function()
									if not st.solved then
										st.light(on, nil)
									end
								end)
								if k == #pz.seq then
									for _, kk in pz.seq do
										st.light(kk, "#7cf29c")
									end
									solved(pz)
								end
							end
						elseif not on then
							st.lastTile = nil
						end
					end
				end
			end
			-- A speedrun's clock.
			if fl.twist == "speedrun" then
				local left = fl.par - (t - floorAt)
				Cards.clock(if left > 0 then `Bonus chest: {math.ceil(left)}s` else "Bonus chest: too slow", left > 0)
			end
			-- Caught?
			-- (Only once you've stood in the floor's start room: never from wherever your character
			-- still was as the floor came up round you.)
			if not arrived then
				arrived = not busy and rm ~= nil and rm.kind == "start" and math.abs(feet - D.Y) < 3
			elseif not busy then
				local reason = D.caught(fl, p.X, feet, p.Z, t, state)
				if reason then
					caught(reason)
				end
			end
		end)

		-- The Depths' soft sounds (the Catacombs' hollow air and drips).
		pcall(function()
			local PlaceSounds = (require :: any)(script.Parent.PlaceSounds)
			PlaceSounds.place("depths", function(_p: Vector3): number
				return if fl then 1 else 0
			end)
		end)
	end)
end

return Depths
