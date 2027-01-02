--!nocheck
-- Runs the game's own Roblox scripts outside Roblox, with Lune (https://lune-org.github.io):
-- loads the place Rojo builds, and runs ModuleScripts from it with `script`, `game`, `require`
-- and the Roblox types set up as in Roblox. Methods Lune doesn't have (Model:PivotTo,
-- GetBoundingBox, events) are filled in here. No physics, rendering or network: enough to run
-- the code that builds things and check what it built.

local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local Emu = {}

local Instance, CFrame, Vector3 = roblox.Instance, roblox.CFrame, roblox.Vector3
local FixedCFrame

-- A signal that never fires (clicks, renders): connecting works, nothing happens.
local function signal()
	local s = {}
	function s:Connect(fn)
		return { Disconnect = function() end, Connected = true }
	end
	function s:Once(fn)
		return s:Connect(fn)
	end
	-- (Nothing fires: a harness that runs module loops parks them here with Emu.onSignalWait.)
	function s:Wait()
		if Emu.onSignalWait then
			Emu.onSignalWait()
		end
	end
	return s
end
-- Frame events (RunService Heartbeat/RenderStepped/Stepped) never fire either, but what connects
-- to them is kept in Emu.frames ({ fn, on, tag }), so a harness can step frames itself
-- (tools/perf/citycensus.luau). Emu.frameTag names whoever connects next.
Emu.frames = {}
Emu.frameTag = "?"
local function frameSignal()
	local s = {}
	function s:Connect(fn)
		local c = { fn = fn, on = true, tag = Emu.frameTag }
		table.insert(Emu.frames, c)
		return {
			Connected = true,
			Disconnect = function()
				c.on = false
			end,
		}
	end
	function s:Once(fn)
		return s:Connect(fn)
	end
	function s:Wait() end
	return s
end
for _, ev in { "Stepped", "PreRender", "PreSimulation", "PostSimulation" } do
	pcall(roblox.implementProperty, "RunService", ev, function()
		return frameSignal()
	end)
end
for _, pair in { { "ClickDetector", "MouseClick" }, { "GuiButton", "Activated" }, { "Instance", "Destroying" }, { "BindableEvent", "Event" }, { "RemoteEvent", "OnClientEvent" }, { "RemoteEvent", "OnServerEvent" }, { "RunService", "RenderStepped" }, { "RunService", "Heartbeat" }, { "GuiButton", "MouseButton1Down" }, { "GuiButton", "MouseButton1Up" }, { "GuiObject", "MouseEnter" }, { "GuiObject", "MouseLeave" }, { "GuiObject", "InputBegan" }, { "GuiObject", "InputEnded" }, { "GuiObject", "InputChanged" }, { "TextBox", "FocusLost" }, { "TextBox", "Focused" }, { "UserInputService", "InputBegan" }, { "UserInputService", "InputChanged" }, { "UserInputService", "InputEnded" }, { "UserInputService", "TouchPinch" }, { "UserInputService", "JumpRequest" }, { "Player", "CharacterAdded" }, { "Players", "PlayerAdded" }, { "Players", "PlayerRemoving" }, { "Instance", "ChildAdded" }, { "Instance", "DescendantAdded" }, { "ProximityPrompt", "Triggered" } } do
	pcall(roblox.implementProperty, pair[1], pair[2], function()
		return if pair[1] == "RunService" then frameSignal() else signal()
	end)
end

-- No other players here, unless a harness puts some in Emu.players.
Emu.players = {}
pcall(roblox.implementMethod, "Players", "GetPlayers", function()
	return table.clone(Emu.players)
end)

-- The emulator stands in for a desktop with a mouse (TouchEnabled and MouseEnabled are set on
-- the service when the place loads: they exist but have no default to read).
pcall(roblox.implementMethod, "UserInputService", "GetMouseLocation", function()
	return roblox.Vector2.new(640, 400)
end)
-- Nobody is typing in a box.
pcall(roblox.implementMethod, "TextBox", "IsFocused", function()
	return false
end)

-- Render-step bindings (client/Sewer's tunnel camera, and the like): no frames run here, so
-- binding does nothing unless a harness hooks it (Emu.onBind / Emu.onUnbind, called as the
-- methods are: self, name, priority, fn), to run render steps by hand.
Emu.onBind = nil :: any
Emu.onUnbind = nil :: any
pcall(roblox.implementMethod, "RunService", "BindToRenderStep", function(...)
	if Emu.onBind then
		Emu.onBind(...)
	end
end)
pcall(roblox.implementMethod, "RunService", "UnbindFromRenderStep", function(...)
	if Emu.onUnbind then
		Emu.onUnbind(...)
	end
end)

-- No frames run here, so nothing waits on them (a menu closing goes at once: client/Motion).
pcall(roblox.implementMethod, "RunService", "IsRunning", function()
	return false
end)

-- Text is measured with the same estimate the screen dumps use (tools/emulate/gui.luau).
pcall(roblox.implementMethod, "TextService", "GetTextSize", function(_, text, size, font)
	local F = roblox.Enum.Font
	local family = if font == F.FredokaOne then "FredokaOne" elseif font == F.LuckiestGuy then "LuckiestGuy" else "BuilderSans"
	local weight = if font == F.BuilderSansExtraBold then 800 elseif font == F.BuilderSansBold then 700 elseif font == F.BuilderSansMedium then 500 else 400
	return roblox.Vector2.new(require("./gui").textWidth(text, size, family, weight), size)
end)

-- JSON, with Lune's serde (the Hall of Fame reads its winners from an attribute: client/HallOfFame).
pcall(roblox.implementMethod, "HttpService", "JSONDecode", function(_, text)
	return require("@lune/serde").decode("json", text)
end)
pcall(roblox.implementMethod, "HttpService", "JSONEncode", function(_, value)
	return require("@lune/serde").encode("json", value)
end)

-- Property change signals never fire here either.
-- A BindableEvent fired with nobody listening in a preview: nothing happens.
pcall(roblox.implementMethod, "BindableEvent", "Fire", function() end)
pcall(roblox.implementMethod, "Instance", "GetPropertyChangedSignal", function()
	return signal()
end)
pcall(roblox.implementMethod, "Instance", "GetAttributeChangedSignal", function()
	return signal()
end)

-- Lune's CFrame.lookAt faces the wrong way (its LookVector points away from the target), so the
-- game code gets a CFrame table with a correct lookAt and everything else from Lune's.
local function lookAt(at, target, up)
	up = up or Vector3.new(0, 1, 0)
	local look = (target - at).Unit
	local right = look:Cross(up)
	if right.Magnitude < 1e-6 then
		right = look:Cross(Vector3.new(0, 0, 1))
	end
	right = right.Unit
	local up2 = right:Cross(look)
	local back = -look
	return CFrame.new(at.X, at.Y, at.Z, right.X, up2.X, back.X, right.Y, up2.Y, back.Y, right.Z, up2.Z, back.Z)
end
FixedCFrame = setmetatable({ lookAt = lookAt }, { __index = CFrame })
Emu.lookAt = lookAt -- (a harness's own cameras)

local function pivotOf(model)
	local ok, wp = pcall(function()
		return model.WorldPivot
	end)
	if ok and wp and model:GetAttribute("EmuPivoted") then
		return wp
	end
	if model.PrimaryPart then
		return model.PrimaryPart.CFrame
	end
	return if ok and wp then wp else CFrame.new()
end

roblox.implementMethod("Model", "GetPivot", function(model)
	return pivotOf(model)
end)
-- (A part's pivot is its CFrame: no PivotOffset in the emulator.)
pcall(function()
	for _, class in { "Part", "MeshPart", "WedgePart", "TrussPart", "CornerWedgePart" } do
		roblox.implementMethod(class, "GetPivot", function(part)
			return part.CFrame
		end)
	end
end)
roblox.implementMethod("Model", "PivotTo", function(model, cf)
	local old = pivotOf(model)
	local delta = cf * old:Inverse()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = delta * d.CFrame
		end
	end
	-- (Kept on the model itself: Lune hands out a new object for the same instance.)
	pcall(function()
		model.WorldPivot = cf
		model:SetAttribute("EmuPivoted", true)
	end)
end)
-- The model's bounding box size in its pivot's frame, as Roblox's (each part's corners).
roblox.implementMethod("Model", "GetExtentsSize", function(model)
	local pivot = pivotOf(model)
	local lo, hi = nil, nil
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local h = d.Size / 2
			for _, c in { Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1) } do
				local p = pivot:PointToObjectSpace(d.CFrame:PointToWorldSpace(h * c))
				lo = if lo then lo:Min(p) else p
				hi = if hi then hi:Max(p) else p
			end
		end
	end
	return if lo and hi then hi - lo else Vector3.new()
end)
-- Model scale, as Roblox keeps it: ScaleTo resizes every part about the pivot.
roblox.implementMethod("Model", "GetScale", function(model)
	return model:GetAttribute("EmuScale") or 1
end)
roblox.implementMethod("Model", "ScaleTo", function(model, k)
	local by = k / (model:GetAttribute("EmuScale") or 1)
	local pivot = pivotOf(model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = pivot:Inverse() * d.CFrame
			d.Size = d.Size * by
			d.CFrame = pivot * (CFrame.new(rel.Position * by) * rel.Rotation)
		end
	end
	model:SetAttribute("EmuScale", k)
end)
roblox.implementMethod("Workspace", "BulkMoveTo", function(_, parts, cfs)
	for i, p in parts do
		p.CFrame = cfs[i]
	end
end)
roblox.implementMethod("Model", "GetBoundingBox", function(model)
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local cf, s = d.CFrame, d.Size / 2
			for _, c in { Vector3.new(1, 1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, 1, -1), Vector3.new(1, -1, -1), Vector3.new(-1, -1, -1) } do
				local w = cf * (s * c)
				lo = lo:Min(w)
				hi = hi:Max(w)
			end
		end
	end
	if lo.X == math.huge then
		return CFrame.new(), Vector3.zero
	end
	return CFrame.new((lo + hi) / 2), hi - lo
end)
-- Nothing arrives later here: with a timeout it gives up at once (nil, as Roblox does once the
-- time is up); without one it's an error, since it would wait forever.
roblox.implementMethod("Instance", "WaitForChild", function(inst, name, timeout)
	local c = inst:FindFirstChild(name)
	if c or timeout then
		return c
	end
	error(`emulator: {inst:GetFullName()} has no {name}`)
end)

-- (Nothing to download here: every mesh and picture is in at once.)
roblox.implementMethod("ContentProvider", "PreloadAsync", function() end)
roblox.implementMethod("TweenService", "Create", function(_, inst, _info, goal)
	local tween, over = {}, {}
	function tween:Play()
		for k, v in goal do
			inst[k] = v
		end
		-- (A harness that sets Emu.tweened hears of each one, and its Completed fires at once.)
		if Emu.tweened then
			Emu.tweened(inst)
			for _, fn in over do
				fn()
			end
		end
	end
	function tween:Cancel() end
	function tween:Pause() end
	tween.Completed = { Connect = function(_, fn) table.insert(over, fn) return { Disconnect = function() end } end, Wait = function() end }
	return tween
end)

local waiting = {}
-- task: spawn runs at once, waits return at once (nothing here runs forever).
local Task = {
	spawn = function(fn, ...)
		local co = coroutine.create(fn)
		local ok, err = coroutine.resume(co, ...)
		if not ok then
			print("ERROR in a task:", err)
		end
		return co
	end,
	defer = function(fn, ...)
		fn(...)
	end,
	-- Delayed work runs when a harness moves time on (Emu.resumeWaits), not before.
	delay = function(_, fn, ...)
		local co = coroutine.create(function(...)
			coroutine.yield()
			fn(...)
		end)
		coroutine.resume(co, ...)
		table.insert(waiting, co)
		return co
	end,
	wait = function()
		local co = coroutine.running()
		if coroutine.isyieldable() then
			table.insert(waiting, co)
			coroutine.yield()
		end
		return 0
	end,
}
-- (A harness that keeps its own time swaps wait and delay for ones that go by it: tools/emulate/handover.)
Emu.task = Task
-- Wakes everything parked in task.wait once (a harness calls this to move time on).
function Emu.resumeWaits()
	local list = waiting
	waiting = {}
	for _, co in list do
		if coroutine.status(co) == "suspended" then
			local ok, err = coroutine.resume(co)
			if not ok then
				print("ERROR in a task:", err)
			end
		end
	end
end

-- Stands in for InsertService:LoadAsset with the mesh packs as Roblox imports them: a Model of
-- MeshParts named by mesh key. Each is marked Imported, so render.mjs turns its geometry half round
-- about Y the way Roblox's glTF import does, and the game's own correction for that gets checked.
function Emu.fakeMeshPacks(emu)
	local Meshes = emu.require(emu.game:GetService("ReplicatedStorage").Shared.Models.Meshes)
	roblox.implementMethod("InsertService", "LoadAsset", function(_, asset)
		local model = Instance.new("Model")
		for key, m in Meshes.MESHES do
			if m.asset == asset then
				local part = Instance.new("MeshPart")
				part.Name = key
				part.Size = m.size
				part:SetAttribute("Mesh", key)
				part:SetAttribute("Imported", true)
				part.Parent = model
			end
		end
		return model
	end)
end

-- Roblox's seeded Random, which Lune doesn't have: the same calls on a small 32-bit generator
-- (mulberry32), so a seed always gives the same run. Not Roblox's own sequence.
Emu.Random = {
	new = function(seed)
		local state = math.floor(seed or os.clock() * 1e6) % 4294967296
		local r = {}
		local function nextFloat()
			state = (state + 0x6D2B79F5) % 4294967296
			local t = state
			t = bit32.bxor(t, bit32.rshift(t, 15)) * bit32.bor(t, 1) % 4294967296
			t = bit32.bxor(t, (t + bit32.bxor(t, bit32.rshift(t, 7)) * bit32.bor(t, 61) % 4294967296) % 4294967296)
			return bit32.bxor(t, bit32.rshift(t, 14)) / 4294967296
		end
		function r:NextNumber(lo, hi)
			lo, hi = lo or 0, hi or 1
			return lo + nextFloat() * (hi - lo)
		end
		function r:NextInteger(lo, hi)
			return lo + math.floor(nextFloat() * (hi - lo + 1))
		end
		return r
	end,
}

function Emu.load(placeFile: string)
	-- (client/WorldLife reads the server clock each frame: real time, unless the check script
	-- sets its own clock in _G.serverTimeNow, before or after loading. Lune lets a method be
	-- implemented only once, so scripts don't implement it themselves.)
	pcall(roblox.implementMethod, "Workspace", "GetServerTimeNow", function(...)
		local now = _G.serverTimeNow
		return if now then now(...) else os.clock()
	end)
	local game = roblox.deserializePlace(fs.readFile(placeFile))
	pcall(function()
		local uis = game:GetService("UserInputService")
		uis.TouchEnabled = false
		uis.MouseEnabled = true
	end)
	-- (A desktop has a keyboard too: the Hud's "Your car (V)" tip reads it.)
	pcall(function()
		game:GetService("UserInputService").KeyboardEnabled = true
	end)
	-- Cameras report the reference screen size (no default otherwise).
	local ws = game:GetService("Workspace")
	pcall(function()
		local cam = ws.CurrentCamera
		if not cam then
			cam = roblox.Instance.new("Camera")
			cam.Parent = ws
			ws.CurrentCamera = cam
		end
		cam.ViewportSize = roblox.Vector2.new(1280, 800)
	end)
	local cache = {}
	local env
	local function run(module)
		-- Lune can hand out a fresh userdata per lookup, so key modules by path, not identity.
		local key = module:GetFullName()
		if cache[key] ~= nil then
			return cache[key]
		end
		-- Optimization level 0: Lune 0.10.x's Luau traps (ud2, "Illegal instruction") on some
		-- optimized bytecode run with a custom environment (data.luau's table.unpack spreads).
		local t = os.clock()
		local code = luau.compile(module.Source, { optimizationLevel = 0 })
		local fn = luau.load(code, { debugName = module:GetFullName(), environment = env(module) })
		Emu.compiling = (Emu.compiling or 0) + os.clock() - t -- (Roblox has them compiled already.)
		-- (Emu.onLoad(module, run): a check that times each module's first load, tools/perf/clientstart.)
		local result = if Emu.onLoad then Emu.onLoad(module, fn) else fn()
		cache[key] = result
		return result
	end
	local function resolve(from, path: string)
		-- Roblox's string requires: "./x" is a sibling, "../x" goes up one more.
		local at = from.Parent
		for part in string.gmatch(path, "[^/]+") do
			if part == "." then
				continue
			elseif part == ".." then
				at = at.Parent
			else
				at = at:FindFirstChild(part) or error(`emulator: can't find {path} from {from:GetFullName()}`)
			end
		end
		return at
	end
	env = function(module)
		local e = setmetatable({
			script = module,
			game = game,
			workspace = game:GetService("Workspace"),
			task = Task,
			require = function(x)
				if type(x) == "string" then
					return run(resolve(module, x))
				end
				return run(x)
			end,
			warn = function(...)
				print("WARN", ...)
			end,
			-- (A harness that films something sets Emu.clock to its own time: tools/emulate/secretprize.)
			os = {
				clock = function()
					return if Emu.clock then Emu.clock() else os.clock()
				end,
				time = os.time,
				date = os.date,
				difftime = os.difftime,
			},
			DateTime = {
				now = function() return { UnixTimestampMillis = os.time() * 1000 } end,
				-- (Only "dddd h:mm A" is asked for anywhere; New York's winter clock.)
				fromUnixTimestamp = function(t) return { FormatLocalTime = function() return (os.date("!%A %I:%M %p", t - 18000):gsub(" 0", " ")) end } end,
			},
			-- Tweens jump straight to where they end: a still picture has no in-between.
			TweenInfo = { new = function(...) return { ... } end },
			-- Ray settings are plain tables here (Workspace:Raycast is stubbed where a check needs it).
			RaycastParams = { new = function() return {} end },
			OverlapParams = { new = function() return {} end },
		}, nil)
		-- Lune's load doesn't follow __index on the environment, so copy the Roblox types in.
		for _, k in { "Instance", "Vector3", "Vector2", "Color3", "UDim", "UDim2", "Enum", "ColorSequence", "ColorSequenceKeypoint", "NumberSequence", "NumberSequenceKeypoint", "NumberRange", "BrickColor", "Rect", "Ray", "Font", "Content", "PhysicalProperties" } do
			e[k] = roblox[k]
		end
		e.CFrame = FixedCFrame
		e.Random = e.Random or Emu.Random
		-- Nothing is laid out here, so screens read a zero size, as before Roblox's first frame.
		e.Instance = setmetatable({
			new = function(class, parent)
				local inst = roblox.Instance.new(class)
				if inst:IsA("GuiBase2d") then
					inst.AbsoluteSize = roblox.Vector2.new(0, 0)
					inst.AbsolutePosition = roblox.Vector2.new(0, 0)
				end
				if parent then
					inst.Parent = parent
				end
				return inst
			end,
		}, { __index = roblox.Instance })
		return e
	end
	return {
		game = game,
		require = function(inst)
			return run(inst)
		end,
	}
end


-- The running lava's pictures (client/LavaFlow) stand in as uploaded, and a beam's offset is kept where a
-- preview can read it. Call it before the game's own modules are required; gives back id -> picture.
function Emu.lavaPictures(emu): { [number]: string }
	local RS = emu.game:GetService("ReplicatedStorage")
	local textures = emu.require(RS.Shared.AuraTextures)
	local names = {}
	for i, k in { "lavamelt", "lavaplates", "lavastream", "lavalake", "softshade" } do
		textures[k] = { id = 9000 + i }
		names[9000 + i] = k
	end
	pcall(roblox.implementMethod, "Beam", "SetTextureOffset", function(self, v)
		self:SetAttribute("Offset", v)
	end)
	return names
end

return Emu
