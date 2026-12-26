--!strict
-- Sparkplug Customs, the build-your-own car workshop (Kegan's pick and approved plan, 2026-12-25:
-- "Build it as shown"). Drive onto a lift at Sparkplug Customs (the Hub's +x/+z field, past the
-- Car Meet lot) and press G: eight steps (BODY, FRONT, BACK, ROOF, ENGINE, TYRES, PANELS, NAME)
-- make a car of your own, with its own name and a number no other car has ("No. 0042").
--
-- Bought parts go on your shelf for good: fitting them again, on this build or another, is free.
-- The engine, tyres and panels make the numbers (PI comes out of them like any car's); the body,
-- front, back and roof make the look (tools/workshop draws each body with its three roofs, and
-- each front and back as a piece of its own, so any front goes with any back).
--
-- Plain arithmetic: the server (server/Workshop), the builder (client/Workshop), the registry
-- (shared/CustomCars) and the tests share it. Every price, level and prize here is Kegan's.

local Workshop = {}

Workshop.NAME = "Sparkplug Customs"
Workshop.STORE = "Workshop_v1" -- per player: shelf, slots, bodies built, prizes paid
Workshop.SERIALS = "WorkshopSerial_v1" -- the next car number, for every server
Workshop.REMOTE = "Workshop"
Workshop.NAME_LEN = 18
Workshop.RENAME = 2500 -- coins
Workshop.SLOT_COINS = 25000 -- the second build slot
Workshop.SLOT_GEMS = 100 -- the third
Workshop.SLOTS_MAX = 3
Workshop.TIP_LEVEL = 5 -- the first-visit tip (and the cheapest body) from this level

export type Part = { id: string, name: string, level: number, price: number }
export type Body = Part & { body: string, grip: number, weight: number, fronts: { string }, roofs: { string } }
export type Build = {
	body: string,
	roof: string,
	front: string,
	back: string,
	engine: string,
	tyres: string,
	panels: string,
	name: string,
	serial: number,
	color: string?,
}

-- The bodies, cheapest first: the web game's body each is drawn on, its grip and weight before
-- tyres and panels, its fronts (its own first) and roofs.
Workshop.BODIES = {
	{ id = "hatch", name = "Hatch", body = "hatch", level = 5, price = 5000, grip = 42, weight = 40, fronts = { "stock", "round", "slim", "quad" }, roofs = { "n", "f", "l" } },
	{ id = "pickup", name = "Pickup", body = "truck", level = 5, price = 5000, grip = 38, weight = 58, fronts = { "stock", "slim", "quad", "hidden" }, roofs = { "n", "f", "l" } },
	{ id = "coupe", name = "Coupe", body = "coupe", level = 8, price = 9000, grip = 46, weight = 46, fronts = { "stock", "round", "slim", "quad" }, roofs = { "n", "f", "l" } },
	{ id = "roadster", name = "Roadster", body = "roadster", level = 8, price = 9000, grip = 48, weight = 38, fronts = { "stock", "round", "slim", "quad" }, roofs = { "n", "f", "l" } },
	{ id = "muscle", name = "Muscle", body = "muscle", level = 10, price = 12000, grip = 40, weight = 56, fronts = { "stock", "round", "slim", "quad" }, roofs = { "n", "f", "l" } },
	{ id = "rally", name = "Rally", body = "rally", level = 14, price = 18000, grip = 52, weight = 46, fronts = { "stock", "round", "slim", "quad" }, roofs = { "n", "f", "l" } },
	{ id = "wedge", name = "Wedge", body = "wedge", level = 20, price = 30000, grip = 54, weight = 40, fronts = { "stock", "round", "quad", "hidden" }, roofs = { "n", "f", "l" } },
	{ id = "super", name = "Super", body = "super", level = 28, price = 45000, grip = 58, weight = 34, fronts = { "stock", "round", "quad", "hidden" }, roofs = { "n", "f", "l" } },
} :: { Body }

-- Engines: power, and the engine note each one sounds (client/EngineSound's classes).
Workshop.ENGINES = {
	{ id = "four", name = "Four", level = 1, price = 0, power = 36, sound = "compact" },
	{ id = "turbo4", name = "Turbo Four", level = 6, price = 6000, power = 48, sound = "sport" },
	{ id = "v6", name = "V6", level = 10, price = 14000, power = 58, sound = "sport" },
	{ id = "v8", name = "V8", level = 16, price = 32000, power = 68, sound = "muscle" },
	{ id = "electric", name = "Electric", level = 20, price = 55000, power = 74, sound = "electric" },
	{ id = "ttv8", name = "Twin-Turbo V8", level = 26, price = 70000, power = 82, sound = "muscle" },
	{ id = "v12", name = "V12", level = 32, price = 120000, power = 90, sound = "super" },
}

-- Tyres: grip added.
Workshop.TYRES = {
	{ id = "street", name = "Street", level = 1, price = 0, grip = 0 },
	{ id = "sport", name = "Sport", level = 8, price = 4000, grip = 6 },
	{ id = "race", name = "Race", level = 16, price = 15000, grip = 12 },
	{ id = "slicks", name = "Slicks", level = 28, price = 35000, grip = 18 },
}

-- Panels: weight taken off.
Workshop.PANELS = {
	{ id = "steel", name = "Steel", level = 1, price = 0, weight = 0 },
	{ id = "alloy", name = "Alloy", level = 12, price = 8000, weight = 6 },
	{ id = "carbon", name = "Carbon", level = 24, price = 30000, weight = 12 },
}

-- The look pieces: the first of each step is free (the body's own front, a clean back, the
-- body's own roof), the others 1,500 (fronts) or 2,000 (backs and roofs) each, once.
Workshop.FRONTS = {
	stock = { name = "Stock", price = 0 },
	round = { name = "Round Eyes", price = 1500 },
	slim = { name = "Slim Strip", price = 1500 },
	quad = { name = "Quad Lamps", price = 1500 },
	hidden = { name = "Pop-Ups", price = 1500 },
}
Workshop.BACKS = {
	{ id = "clean", name = "Clean", price = 0 },
	{ id = "ducktail", name = "Ducktail", price = 2000 },
	{ id = "lightbar", name = "Light Bar", price = 2000 },
	{ id = "wing", name = "Race Wing", price = 2000 },
}
Workshop.ROOF_PRICE = 2000
-- Each body's roofs by name (n, f, l as tools/workshop/cars.mjs draws them).
Workshop.ROOFS = {
	hatch = { n = "Standard", f = "Fastback", l = "Chop Top" },
	pickup = { n = "Standard", f = "Long Cab", l = "Chop Top" },
	coupe = { n = "Standard", f = "Fastback", l = "Chop Top" },
	roadster = { n = "Open", f = "Roll Bar", l = "Hardtop" },
	muscle = { n = "Standard", f = "Fastback", l = "Chop Top" },
	rally = { n = "Standard", f = "Fastback", l = "Chop Top" },
	wedge = { n = "Standard", f = "Fastback", l = "Chop Top" },
	super = { n = "Standard", f = "Fastback", l = "Chop Top" },
}

-- The paints a build can wear (its paint is changed like any car's at the Paint Shop after).
Workshop.COLORS = { "#e53935", "#ff7a1a", "#ffd600", "#2e7d32", "#00b8d4", "#1565c0", "#7b2ff7", "#fafafa", "#212121" }

-- The eight steps, in order.
Workshop.STEPS = { "BODY", "FRONT", "BACK", "ROOF", "ENGINE", "TIRES", "PANELS", "NAME" }

local function find(list: { any }, id: any): any?
	for _, p in list do
		if p.id == id then
			return p
		end
	end
	return nil
end

function Workshop.body(id: any): Body?
	return find(Workshop.BODIES, id)
end
function Workshop.engine(id: any): any?
	return find(Workshop.ENGINES, id)
end
function Workshop.tyres(id: any): any?
	return find(Workshop.TYRES, id)
end
function Workshop.panels(id: any): any?
	return find(Workshop.PANELS, id)
end
function Workshop.back(id: any): any?
	return find(Workshop.BACKS, id)
end

-- The car a build is drawn from (tools/workshop: "cw_<body>_<roof>").
function Workshop.base(b: Build): string
	return `cw_{b.body}_{b.roof}`
end

-- A build's model id: "cw:<number>".
function Workshop.model(serial: number): string
	return `cw:{math.floor(serial)}`
end
function Workshop.isCustom(model: any): boolean
	return type(model) == "string" and string.sub(model, 1, 3) == "cw:"
end

-- "No. 0042".
function Workshop.number(serial: number): string
	return string.format("No. %04d", math.floor(serial))
end

-- A fresh build: the cheapest body, its own front and roof, a clean back, stock parts.
function Workshop.starter(): Build
	return { body = "hatch", roof = "n", front = "stock", back = "clean", engine = "four", tyres = "street", panels = "steel", name = "", serial = 0, color = Workshop.COLORS[1] }
end

-- Shelf keys: each part a player has bought.
function Workshop.parts(b: Build): { string }
	return {
		`body:{b.body}`,
		`front:{b.front}`,
		`back:{b.back}`,
		`roof:{b.body}:{b.roof}`,
		`engine:{b.engine}`,
		`tyres:{b.tyres}`,
		`panels:{b.panels}`,
	}
end

-- What a shelf key costs, and the level it's sold from (nil: no such part).
function Workshop.part(key: string): (number?, number?)
	local kind, a, b = string.match(key, "^(%a+):([%w_]+):?([%w_]*)$")
	if kind == "body" then
		local p = Workshop.body(a)
		return if p then p.price else nil, if p then p.level else nil
	elseif kind == "engine" then
		local p = Workshop.engine(a)
		return if p then p.price else nil, if p then p.level else nil
	elseif kind == "tyres" then
		local p = Workshop.tyres(a)
		return if p then p.price else nil, if p then p.level else nil
	elseif kind == "panels" then
		local p = Workshop.panels(a)
		return if p then p.price else nil, if p then p.level else nil
	elseif kind == "front" then
		local p = Workshop.FRONTS[a :: string]
		return if p then p.price else nil, if p then 1 else nil
	elseif kind == "back" then
		local p = Workshop.back(a)
		return if p then p.price else nil, if p then 1 else nil
	elseif kind == "roof" and b ~= "" then
		local names = Workshop.ROOFS[a :: string]
		if not names or not names[b :: string] then
			return nil, nil
		end
		return if b == "n" then 0 else Workshop.ROOF_PRICE, 1
	end
	return nil, nil
end

-- Whether a key is free for everyone (the first of each step: nothing to buy).
function Workshop.free(key: string): boolean
	local price = Workshop.part(key)
	return price == 0
end

-- What a build costs a player with this shelf (bought parts are free again).
function Workshop.cost(b: Build, shelf: { [string]: boolean }?): number
	local total = 0
	local seen: { [string]: boolean } = {}
	for _, k in Workshop.parts(b) do
		if not seen[k] and not (shelf and shelf[k]) then
			seen[k] = true
			total += Workshop.part(k) or 0
		end
	end
	return total
end

-- Everything in a build, bought new: its value (a car's price, which the garage's upgrades and
-- scrap screens go by).
function Workshop.value(b: Build): number
	return Workshop.cost(b, nil)
end

-- The level a build races from (the racing licence): its highest-level part.
function Workshop.level(b: Build): number
	local lv = 1
	for _, k in Workshop.parts(b) do
		local _, l = Workshop.part(k)
		lv = math.max(lv, l or 1)
	end
	return lv
end

-- A build's numbers before upgrades: power from the engine, grip from the body and tyres, weight
-- from the body less the panels' saving.
function Workshop.stats(b: Build): (number, number, number)
	local body = Workshop.body(b.body) :: Body
	local e = Workshop.engine(b.engine)
	local t = Workshop.tyres(b.tyres)
	local p = Workshop.panels(b.panels)
	return e and e.power or 36, (body and body.grip or 40) + (t and t.grip or 0), (body and body.weight or 50) - (p and p.weight or 0)
end

-- PI before upgrades (data.performance's sum, without upgrades or mods).
function Workshop.pi(b: Build): number
	local power, grip, weight = Workshop.stats(b)
	return math.floor(power * 0.6 + grip * 0.3 + (100 - weight) * 0.1 + 0.5)
end

-- The engine note a build sounds.
function Workshop.sound(b: Build): string
	local e = Workshop.engine(b.engine)
	return e and e.sound or "compact"
end

-- A car name a player typed: trimmed, letters, numbers, spaces and a few marks, at most NAME_LEN.
function Workshop.cleanName(text: any): string?
	if type(text) ~= "string" then
		return nil
	end
	local s = string.gsub(text, "[^%w %-'!%.&]", "")
	s = string.gsub(s, "%s+", " ")
	s = string.match(s, "^%s*(.-)%s*$") or ""
	if #s < 1 or #s > Workshop.NAME_LEN then
		return nil
	end
	return s
end

-- Whether a build is whole and every piece fits its body. Returns why not ("body", "front", ...).
function Workshop.check(b: any): string?
	if type(b) ~= "table" then
		return "build"
	end
	local body = Workshop.body(b.body)
	if not body then
		return "body"
	end
	if type(b.front) ~= "string" or not table.find(body.fronts, b.front) then
		return "front"
	end
	if not Workshop.back(b.back) then
		return "back"
	end
	if type(b.roof) ~= "string" or not table.find(body.roofs, b.roof) then
		return "roof"
	end
	if not Workshop.engine(b.engine) then
		return "engine"
	end
	if not Workshop.tyres(b.tyres) then
		return "tyres"
	end
	if not Workshop.panels(b.panels) then
		return "panels"
	end
	return nil
end

-- A clean copy of a build sent from a screen (only the known fields).
function Workshop.clean(b: any): Build?
	if Workshop.check(b) then
		return nil
	end
	local color = if type(b.color) == "string" and string.match(b.color, "^#%x%x%x%x%x%x$") then b.color else Workshop.COLORS[1]
	return {
		body = b.body,
		roof = b.roof,
		front = b.front,
		back = b.back,
		engine = b.engine,
		tyres = b.tyres,
		panels = b.panels,
		name = if type(b.name) == "string" then string.sub(b.name, 1, 40) else "",
		serial = if type(b.serial) == "number" then math.floor(b.serial) else 0,
		color = color,
	}
end

-- The parts a player at `level` may fit; returns the first one out of reach, and its level.
function Workshop.reach(b: Build, level: number): (string?, number?)
	for _, k in Workshop.parts(b) do
		local _, l = Workshop.part(k)
		if (l or 1) > level then
			return k, l
		end
	end
	return nil, nil
end

-- The car data (data.carDef's shape) a build stands for: its own name, numbers, value and level.
-- custom: never sold, traded or listed (only ever the player's own build); pack + roll: data's own
-- lists skip it, and it's licensed like a rolled car (from its highest part's level).
function Workshop.def(b: Build, base: any?): any
	local power, grip, weight = Workshop.stats(b)
	local body = Workshop.body(b.body) :: Body
	local def: any = {}
	if type(base) == "table" then
		for k, v in base do
			def[k] = v
		end
	end
	def.id = Workshop.model(b.serial)
	def.name = if b.name ~= "" then b.name else `{body and body.name or "Custom"} {Workshop.number(b.serial)}`
	def.body = body and body.body or "hatch"
	def.price = Workshop.value(b)
	def.unlockLevel = Workshop.level(b)
	def.power, def.grip, def.weight = power, grip, weight
	def.pack, def.roll, def.custom = true, true, true
	def.bucks = nil
	def.parked = nil
	def.skill = def.skill or "smooth"
	def.likes = def.likes or { "tuner", "hq", "arcade" }
	def.colors = { b.color or Workshop.COLORS[1] }
	def.serial = b.serial
	def.base = Workshop.base(b)
	def.front, def.back = b.front, b.back
	def.sound = Workshop.sound(b)
	return def
end

-- The garage's spoiler mods (data.MODS slot "spoiler"; a build's back piece takes their place).
-- (Read from the game data in the game; plain Luau tests have these.)
Workshop.SPOILERS = { ducktail = true, gtwing = true, attackwing = true, swanneck = true, skydeck = true }
local spoilersRead = false
function Workshop.spoilered(mods: any): boolean
	local env = (getfenv(1) :: any)
	if not spoilersRead and env.game then
		spoilersRead = true
		pcall(function()
			local data = require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("data")) :: any
			local set = {}
			for _, m in data.MODS do
				if m.slot == "spoiler" then
					set[m.id] = true
				end
			end
			Workshop.SPOILERS = set
		end)
	end
	for _, id in (if type(mods) == "table" then mods else {}) do
		if Workshop.SPOILERS[id] then
			return true
		end
	end
	return false
end

-- A player's record in STORE, cleaned: shelf (bought parts), slots, bodies built, prizes paid.
function Workshop.cleanRecord(raw: any): any
	local r = { shelf = {}, slots = 1, built = {}, paid = {}, wins = {} }
	if type(raw) ~= "table" then
		return r
	end
	if type(raw.shelf) == "table" then
		for k, v in raw.shelf do
			if type(k) == "string" and v == true and Workshop.part(k) ~= nil then
				r.shelf[k] = true
			end
		end
	end
	r.slots = math.clamp(math.floor(tonumber(raw.slots) or 1), 1, Workshop.SLOTS_MAX)
	if type(raw.built) == "table" then
		for k, v in raw.built do
			if type(k) == "string" and v == true and Workshop.body(k) then
				r.built[k] = true
			end
		end
	end
	if type(raw.paid) == "table" then
		for k, v in raw.paid do
			if type(k) == "string" and v == true then
				r.paid[k] = true
			end
		end
	end
	return r
end

-- What the next build slot costs: { coins } or { gems }, or nil when every slot is open.
function Workshop.nextSlot(slots: number): any?
	if slots <= 1 then
		return { coins = Workshop.SLOT_COINS }
	elseif slots == 2 then
		return { gems = Workshop.SLOT_GEMS }
	end
	return nil
end

return Workshop
