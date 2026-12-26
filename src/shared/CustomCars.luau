--!strict
-- Every Sparkplug Customs build in play (shared/Workshop): each is a car of its own, "cw:<number>",
-- with its own name and numbers. They aren't in the game data's CARS (no shop, roll, crate or list
-- ever shows one), so this teaches the game about each one as it comes into play:
--
--   data.carDef("cw:42") gives the build's own car data (Workshop.def), so the garage, upgrades,
--   races and PI treat it like any car;
--   Catalog.MODELS["cw:42"] is its drawing: the base car's core (tools/workshop: the body with its
--   roof, front and back taken off) with its front and back pieces ("kit:<base>:front:<id>",
--   "kit:<base>:back:<id>") added on, and the base car's mods, panels, stripes, wheels, trim, seat
--   and hat spot stand for it too (so Mods.fit, Paint, Panels, Trim and Builder need nothing new).
--
-- The server registers each player's builds when their town opens (server/Workshop) and keeps
-- them in ReplicatedStorage.CustomCars (a StringValue per car, its build as JSON), which every
-- screen watches.

local env = (getfenv(1) :: any)
local Workshop = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Workshop"))
	else (require :: any)("./Workshop")) :: any

local CustomCars = {}

CustomCars.FOLDER = "CustomCars"

local defs: { [string]: any } = {}
local builds: { [string]: any } = {}
local data: any = nil
local Catalog: any = nil
-- Each base car's own mod, panel and stripe models ("mod:<base>:" names), found once.
local extras: { [string]: { string } }? = nil
local listeners: { (string) -> () } = {}

-- Teaches data.carDef about the builds (once). cat: shared/Models/Catalog (nil in tests).
function CustomCars.install(gameData: any, cat: any?)
	if data then
		return
	end
	data = gameData
	Catalog = cat
	local own = gameData.carDef
	gameData.carDef = function(id: any): any
		local d = defs[id]
		if d then
			return d
		end
		return own(id)
	end
end

-- The build behind a custom car, or nil.
function CustomCars.build(model: any): any?
	return builds[model]
end

function CustomCars.def(model: any): any?
	return defs[model]
end

-- Called (with the model) whenever a build is registered or changes.
function CustomCars.onChange(fn: (string) -> ())
	table.insert(listeners, fn)
end

local function scanExtras(): { [string]: { string } }
	if extras then
		return extras
	end
	local out: { [string]: { string } } = {}
	if Catalog then
		for name in Catalog.MODELS do
			local kind, base, rest = string.match(name, "^(%a+):(cw_[%w_]+):(.+)$")
			if base and (kind == "mod" or kind == "panel") then
				out[base] = out[base] or {}
				table.insert(out[base], `{kind}:%s:{rest}`)
			end
		end
		for name in Catalog.MODELS do
			local base = string.match(name, "^stripe:(cw_[%w_]+)$")
			if base then
				out[base] = out[base] or {}
				table.insert(out[base], "stripe:%s")
			end
		end
	end
	extras = out
	return out
end

-- The custom car's drawing and the tables that point into it.
local function draw(model: string, b: any)
	if not Catalog then
		return
	end
	local base = Workshop.base(b)
	local core = Catalog.MODELS[base]
	if not core then
		return
	end
	local front = Catalog.MODELS[`kit:{base}:front:{b.front}`] or {}
	local back = Catalog.MODELS[`kit:{base}:back:{b.back}`] or {}
	local parts = table.clone(core)
	for _, p in front do
		table.insert(parts, p)
	end
	for _, p in back do
		table.insert(parts, p)
	end
	Catalog.MODELS[model] = parts
	for _, key in { "MOD_DROPS", "WHEELS", "RIMS", "STANCE", "PANEL_DROPS", "CABINS", "HAT_SPOTS", "TOWN_SIZE", "SPINS" } do
		local t = Catalog[key]
		if t then
			t[model] = t[base]
		end
	end
	-- Trim: the core's own, then the front's and back's, moved past the parts before them.
	local TRIM = Catalog.TRIM
	if TRIM then
		local merged: { [string]: { number } } = {}
		local function add(from: any, offset: number)
			for kind, list in from or {} do
				merged[kind] = merged[kind] or {}
				for _, i in list do
					table.insert(merged[kind], i + offset)
				end
			end
		end
		add(TRIM[base], 0)
		add(TRIM[`kit:{base}:front:{b.front}`], #core)
		add(TRIM[`kit:{base}:back:{b.back}`], #core + #front)
		TRIM[model] = merged
	end
	for _, pattern in scanExtras()[base] or {} do
		Catalog.MODELS[string.format(pattern, model)] = Catalog.MODELS[string.format(pattern, base)]
	end
	-- (A refit keeps its name: the old drawing kept by the model builder goes.)
	if env.game then
		local Builder = require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Builder")) :: any
		Builder.forget(model)
	end
end

-- A drawing of a build that isn't a car yet (the builder's picture of it and its choices):
-- "cwp:<base>:<front>:<back>", drawn once. Returns its name (nil: no such drawing).
function CustomCars.preview(b: any): string?
	if not Catalog or Workshop.check(b) then
		return nil
	end
	local name = `cwp:{Workshop.base(b)}:{b.front}:{b.back}`
	if not Catalog.MODELS[name] then
		draw(name, b)
	end
	return if Catalog.MODELS[name] then name else nil
end

-- Registers (or updates) a build as its own car. Returns its model id.
function CustomCars.register(b: any): string?
	local clean = Workshop.clean(b)
	if not clean or clean.serial <= 0 then
		return nil
	end
	local model = Workshop.model(clean.serial)
	builds[model] = clean
	defs[model] = Workshop.def(clean)
	draw(model, clean)
	for _, fn in listeners do
		task.spawn(fn, model)
	end
	return model
end

-- Registers every build in a save's garage (before its town opens, so its cars draw at once).
function CustomCars.fromSave(save: any, share: boolean?)
	if type(save) ~= "table" or type(save.cars) ~= "table" then
		return
	end
	for _, c in save.cars do
		if type(c) == "table" and Workshop.isCustom(c.model) and type(c.build) == "table" then
			if share then
				CustomCars.share(c.build)
			else
				CustomCars.register(c.build)
			end
		end
	end
end

-- The JSON a build travels as.
function CustomCars.encode(b: any): string
	local HttpService = game:GetService("HttpService")
	return HttpService:JSONEncode(b)
end

-- Server: every registered build, shared with every screen through ReplicatedStorage.
function CustomCars.share(b: any): string?
	local model = CustomCars.register(b)
	if not model then
		return nil
	end
	local RS = game:GetService("ReplicatedStorage")
	local folder = RS:FindFirstChild(CustomCars.FOLDER)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = CustomCars.FOLDER
		folder.Parent = RS
	end
	local v = folder:FindFirstChild(model) :: StringValue?
	if not v then
		local nv = Instance.new("StringValue")
		nv.Name = model
		nv.Value = CustomCars.encode(builds[model])
		nv.Parent = folder
	else
		v.Value = CustomCars.encode(builds[model])
	end
	return model
end

-- Client: registers every shared build, now and as they come.
function CustomCars.watch()
	local RS = game:GetService("ReplicatedStorage")
	local HttpService = game:GetService("HttpService")
	local folder = RS:WaitForChild(CustomCars.FOLDER, math.huge) :: Folder
	local function take(v: Instance)
		if not v:IsA("StringValue") then
			return
		end
		local function read()
			local ok, b = pcall(function()
				return HttpService:JSONDecode((v :: StringValue).Value)
			end)
			if ok then
				CustomCars.register(b)
			end
		end
		read()
		v:GetPropertyChangedSignal("Value"):Connect(read)
	end
	for _, v in folder:GetChildren() do
		take(v)
	end
	folder.ChildAdded:Connect(take)
end

-- A custom car's sound class (client/EngineSound), or nil for any other car.
function CustomCars.sound(model: any): string?
	local d = defs[model]
	return d and d.sound or nil
end

return CustomCars
