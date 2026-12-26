--!strict
-- Fills ReplicatedStorage.ModelLibrary on this device: a copy of every building (as "<id>", its
-- first level) and car, with the cars' stripes, for the shop's and garage's pictures, the placement
-- ghost, the Hub's show cars and the rest.
--
-- The server used to build them and share them, about 15,000 parts that every joining player
-- received before anything else of the game: with the mesh library they added about a second to
-- every join (Studio 2026-12-26). This device has the same models (shared/Models/Catalog), so it
-- builds its own once the loading screen has lifted, a sliver of a frame at a time, and any one
-- that's asked for sooner straight away (want).
-- The server still shares, in the same folders, the ones only it can make: Sparkplug Customs
-- builds, buildings at higher levels ("<id>@<level>") and the suburbs' homes (server/init).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Models = Shared:WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Catalog = require(Models:WaitForChild("Catalog")) :: any
local Detail = require(script.Parent.Detail)
local Picking = require(script.Parent.Picking)

local ModelShelf = {}

local BUDGET, BUDGET_LOW = 0.004, 0.003 -- seconds of a frame spent building
local PATIENCE = 60 -- seconds to wait for a model's meshes before building it as it is

local LANDMARKS = { "landmark:vanguard", "landmark:globe" }

-- What goes on the shelf: { folder, name there, model, paint }, buildings first (the level-up's and
-- the shop's pictures, a new player's first).
type Item = { kind: string, id: string, model: string, paint: Color3? }
local items: { Item } = {}
local byKey: { [string]: Item } = {}
local listed = false

local function list()
	if listed then
		return
	end
	listed = true
	local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
	local function add(kind: string, id: string, model: string?, paint: Color3?)
		-- (Only what this device has the parts of: the server shares the rest.)
		if model and Catalog.MODELS[model] then
			local item: Item = { kind = kind, id = id, model = model, paint = paint }
			table.insert(items, item)
			byKey[`{kind}/{id}`] = item
		end
	end
	for _, def in data.BUILDINGS do
		add("Buildings", def.id, Builder.buildingName(def.id, 1))
	end
	for _, name in LANDMARKS do
		add("Buildings", name, name)
	end
	for _, car in data.CARS do
		add("Cars", car.id, car.id, Color3.fromHex(car.colors[1]))
		add("Stripes", car.id, `stripe:{car.id}`)
	end
end

local function put(item: Item, anyway: boolean?): boolean
	local lib = ReplicatedStorage:FindFirstChild("ModelLibrary")
	local folder = lib and lib:FindFirstChild(item.kind)
	if not folder then
		return false
	end
	if folder:FindFirstChild(item.id) then
		return true
	end
	if not anyway and not Builder.complete(item.model) then
		return false
	end
	local m = Builder.take(item.model, item.paint)
	if m then
		m.Name = item.id
		m.Parent = folder
	end
	return true
end

-- Something needs this one now: it's built straight away if its meshes are here.
function ModelShelf.want(kind: string, id: string)
	list()
	local item = byKey[`{kind}/{id}`]
	if item then
		pcall(put, item)
	end
end

-- The library's model of that kind and id, built now if this device can and hasn't yet; nil if it
-- isn't in (yet).
function ModelShelf.find(kind: string, id: string): Instance?
	local lib = ReplicatedStorage:FindFirstChild("ModelLibrary")
	local folder = lib and lib:FindFirstChild(kind)
	if not folder then
		return nil
	end
	local hit = folder:FindFirstChild(id)
	if not hit then
		ModelShelf.want(kind, id)
		hit = folder:FindFirstChild(id)
	end
	return hit
end

function ModelShelf.start()
	task.spawn(function()
		-- (Not behind the loading screen, where it would only make it longer.)
		while Picking.active() do
			task.wait(0.5)
		end
		local lib = ReplicatedStorage:WaitForChild("ModelLibrary", 600)
		if not lib then
			return
		end
		for _, kind in { "Buildings", "Cars", "Stripes" } do
			lib:WaitForChild(kind, 60)
		end
		list()
		local budget = if Detail.low() then BUDGET_LOW else BUDGET
		local left = table.clone(items)
		local from = os.clock()
		while #left > 0 do
			local waiting: { Item } = {}
			local anyway = os.clock() - from > PATIENCE
			local slice = os.clock()
			for _, item in left do
				local ok, done = pcall(put, item, anyway)
				if ok and not done then
					table.insert(waiting, item)
				elseif not ok then
					warn(`[Cartopia] model {item.model}: {done}`)
				end
				if os.clock() - slice > budget then
					task.wait()
					slice = os.clock()
				end
			end
			left = waiting
			if #left > 0 then
				task.wait(1)
			end
		end
		lib:SetAttribute("Ready", true)
	end)
end

return ModelShelf
