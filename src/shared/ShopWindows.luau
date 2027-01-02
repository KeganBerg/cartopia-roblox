--!strict
-- What stands in a shop's front window: a low bench just behind the glass with the shop's own things
-- on it (donuts at the Donut Shop, tyres at the Tire Shop...). Arithmetic only: shared/WindowRooms
-- places these in the rooms it cuts behind the street windows, and client/WindowRooms builds them
-- near the camera.

local ShopWindows = {}

-- One piece of a thing: across from its middle, up from the bench (bottom and top), width, depth,
-- colour, shape ("Cyl" standing up, "Ball", else a block) and material. In studs at full size.
export type Bit = { u: number, y0: number, y1: number, w: number, d: number, c: string, s: string?, m: string? }
export type Thing = { wide: number, tall: number, deep: number, bits: { Bit } }

local function thing(bits: { { any } }): Thing
	local out: { Bit } = {}
	local wide, tall, deep = 0, 0, 0
	for _, b in bits do
		table.insert(out, { u = b[1], y0 = b[2], y1 = b[3], w = b[4], d = b[5], c = b[6], s = b[7], m = b[8] })
		wide = math.max(wide, (math.abs(b[1]) + b[4] / 2) * 2)
		tall = math.max(tall, b[3])
		deep = math.max(deep, b[5])
	end
	return { wide = wide, tall = tall, deep = deep, bits = out }
end

-- A cake stand: a foot, a stem and its plate, what's on it starting at 0.5.
local function stand(top: { { any } }): Thing
	local bits = { { 0, 0, 0.06, 0.45, 0.45, "#dfe4e6", "Cyl" }, { 0, 0.06, 0.42, 0.14, 0.14, "#dfe4e6", "Cyl" }, { 0, 0.42, 0.5, 1, 0.8, "#eef1f2", "Cyl" } }
	for _, b in top do
		table.insert(bits, b)
	end
	return thing(bits)
end
local function can(c: string, lid: string): Thing
	return thing({ { -0.3, 0, 0.62, 0.42, 0.42, c, "Cyl" }, { -0.3, 0.62, 0.7, 0.3, 0.3, lid, "Cyl" }, { 0.26, 0, 0.46, 0.5, 0.36, c }, { 0.26, 0.46, 0.58, 0.16, 0.16, lid, "Cyl" } })
end
-- (Seen from the front: each tyre a dark drum with the wheel's pale hub on top.)
local TYRES = thing({ { 0, 0, 0.32, 1.1, 0.8, "#23272a", "Cyl" }, { 0, 0.32, 0.37, 0.86, 0.66, "#3a4045", "Cyl" }, { 0, 0.37, 0.69, 1.1, 0.8, "#23272a", "Cyl" }, { 0, 0.69, 0.74, 0.86, 0.66, "#3a4045", "Cyl" }, { 0, 0.74, 1.06, 1.1, 0.8, "#23272a", "Cyl" }, { 0, 1.06, 1.1, 0.62, 0.5, "#c7ced2", "Cyl", "Metal" } })
local function boxes(a: string, b: string, c: string): Thing
	return thing({ { -0.28, 0, 0.5, 0.56, 0.5, a }, { 0.3, 0, 0.36, 0.52, 0.5, b }, { -0.24, 0.5, 0.86, 0.44, 0.44, c }, { -0.28, 0.16, 0.3, 0.57, 0.52, "#f4f5f5" } })
end
local function books(a: string, b: string, c: string, d: string): Thing
	return thing({ { 0, 0, 0.16, 0.9, 0.62, a }, { 0.04, 0.16, 0.3, 0.82, 0.6, b }, { -0.05, 0.3, 0.46, 0.78, 0.58, c }, { -0.05, 0.46, 0.95, 0.5, 0.12, d } })
end
local DISC = thing({ { 0, 0, 0.1, 0.5, 0.4, "#4a5258" }, { 0, 0.1, 0.24, 0.9, 0.7, "#b4bcc1", "Cyl", "Metal" }, { 0, 0.24, 0.38, 0.5, 0.42, "#d6dcdf", "Cyl", "Metal" }, { 0.44, 0.1, 0.4, 0.2, 0.44, "#d23c30" } })
local TOOLBOX = thing({ { 0, 0, 0.5, 1, 0.5, "#c7362c", nil, "Metal" }, { 0, 0.5, 0.58, 1.04, 0.54, "#8f2620", nil, "Metal" }, { 0, 0.58, 0.72, 0.4, 0.1, "#2b3136" }, { 0, 0.2, 0.28, 0.2, 0.53, "#d9dee1", nil, "Metal" } })
local ENGINE = thing({ { 0, 0, 0.16, 0.9, 0.5, "#39424a" }, { 0, 0.16, 0.62, 0.72, 0.54, "#8f989e", nil, "Metal" }, { -0.24, 0.62, 0.84, 0.26, 0.44, "#c7362c" }, { 0.24, 0.62, 0.84, 0.26, 0.44, "#c7362c" }, { 0, 0.84, 0.96, 0.4, 0.3, "#d6dcdf", "Cyl", "Metal" } })
local PIPES = thing({ { -0.3, 0, 1, 0.24, 0.24, "#c9d0d4", "Cyl", "Metal" }, { 0.05, 0, 0.78, 0.24, 0.24, "#aab2b7", "Cyl", "Metal" }, { 0.4, 0, 1.1, 0.24, 0.24, "#d6dcdf", "Cyl", "Metal" }, { 0.05, 0, 0.1, 1.1, 0.4, "#39424a" } })
local function crate(a: string, b: string): Thing
	return thing({
		{ 0, 0, 0.42, 1.1, 0.7, "#a9794b", nil, "Wood" },
		{ -0.34, 0.3, 0.64, 0.34, 0.34, a, "Ball" }, { 0, 0.3, 0.64, 0.34, 0.34, b, "Ball" }, { 0.34, 0.3, 0.64, 0.34, 0.34, a, "Ball" },
		{ -0.17, 0.52, 0.86, 0.34, 0.34, b, "Ball" }, { 0.17, 0.52, 0.86, 0.34, 0.34, a, "Ball" },
	})
end
local function shake(c: string): Thing
	return thing({ { 0, 0, 0.1, 0.4, 0.4, "#dfe4e6", "Cyl" }, { 0, 0.1, 0.72, 0.34, 0.34, c, "Cyl" }, { 0, 0.62, 0.98, 0.36, 0.36, "#f7f7f5", "Ball" }, { 0, 0.92, 1.06, 0.14, 0.14, "#d22b36", "Ball" } })
end
local function cone(c: string): Thing
	return thing({ { 0, 0, 0.12, 0.46, 0.46, "#8a6a4a", "Cyl" }, { 0, 0.12, 0.44, 0.24, 0.24, "#d79a52", "Cyl" }, { 0, 0.44, 0.58, 0.38, 0.38, "#e0a862", "Cyl" }, { 0, 0.5, 0.98, 0.48, 0.48, c, "Ball" } })
end
local BURGER = stand({ { 0, 0.5, 0.64, 0.66, 0.6, "#d99a4a", "Cyl" }, { 0, 0.64, 0.72, 0.74, 0.66, "#5fae3c", "Cyl" }, { 0, 0.72, 0.84, 0.68, 0.62, "#5f3520", "Cyl" }, { 0, 0.84, 0.9, 0.72, 0.64, "#f4c130", "Cyl" }, { 0, 0.9, 1.14, 0.66, 0.6, "#d99a4a", "Cyl" } })
local PIZZA = stand({ { 0, 0.5, 0.58, 0.96, 0.78, "#d49a50", "Cyl" }, { 0, 0.58, 0.62, 0.82, 0.66, "#f2b33a", "Cyl" }, { -0.18, 0.62, 0.66, 0.18, 0.18, "#c0392b", "Cyl" }, { 0.16, 0.62, 0.66, 0.18, 0.18, "#c0392b", "Cyl" } })
local PIZZA_BOXES = thing({ { 0, 0, 0.16, 1, 0.8, "#e9dcc4" }, { 0, 0.16, 0.19, 0.98, 0.78, "#c0392b" }, { 0, 0.19, 0.35, 1, 0.8, "#e9dcc4" }, { 0, 0.35, 0.38, 0.98, 0.78, "#c0392b" }, { 0, 0.38, 0.54, 1, 0.8, "#e9dcc4" } })
local function donuts(a: string, b: string): Thing
	return stand({ { -0.25, 0.5, 0.62, 0.44, 0.44, "#cf9650", "Cyl" }, { -0.25, 0.62, 0.7, 0.42, 0.42, a, "Cyl" }, { 0.25, 0.5, 0.62, 0.44, 0.44, "#cf9650", "Cyl" }, { 0.25, 0.62, 0.7, 0.42, 0.42, b, "Cyl" }, { 0, 0.7, 0.82, 0.44, 0.44, "#cf9650", "Cyl" }, { 0, 0.82, 0.9, 0.42, 0.42, "#6b3f26", "Cyl" } })
end
local CUPS = thing({ { -0.28, 0, 0.5, 0.34, 0.34, "#f5f6f6", "Cyl" }, { -0.28, 0.14, 0.36, 0.36, 0.36, "#7a4f30", "Cyl" }, { -0.28, 0.5, 0.57, 0.37, 0.37, "#2f3437", "Cyl" }, { 0.24, 0, 0.7, 0.5, 0.36, "#6b4226" }, { 0.24, 0.24, 0.48, 0.52, 0.38, "#e9edee" } })
local CAKE = stand({ { 0, 0.5, 0.78, 0.74, 0.62, "#6b3f26", "Cyl" }, { 0, 0.78, 0.86, 0.76, 0.64, "#f7f7f5", "Cyl" }, { 0, 0.84, 1, 0.16, 0.16, "#d22b36", "Ball" } })
local PIE = stand({ { 0, 0.5, 0.66, 0.84, 0.7, "#d49a50", "Cyl" }, { 0, 0.66, 0.72, 0.7, 0.58, "#b8323a", "Cyl" } })
local function prize(c: string, ear: string): Thing
	return thing({ { 0, 0, 0.5, 0.5, 0.5, c, "Ball" }, { 0, 0.4, 0.84, 0.44, 0.44, c, "Ball" }, { -0.17, 0.74, 0.94, 0.2, 0.2, ear, "Ball" }, { 0.17, 0.74, 0.94, 0.2, 0.2, ear, "Ball" } })
end
local function pins(c: string): Thing
	local bits = {}
	for _, u in { -0.34, 0 } do
		table.insert(bits, { u, 0, 0.6, 0.26, 0.26, "#f5f6f6", "Cyl" })
		table.insert(bits, { u, 0.56, 0.84, 0.2, 0.2, "#f5f6f6", "Ball" })
		table.insert(bits, { u, 0.46, 0.53, 0.27, 0.27, "#c7362c", "Cyl" })
	end
	table.insert(bits, { 0.44, 0, 0.52, 0.52, 0.52, c, "Ball" })
	return thing(bits)
end
local function parcel(a: string, tape: string): Thing
	return thing({ { -0.14, 0, 0.52, 0.8, 0.56, a }, { -0.14, 0, 0.53, 0.12, 0.58, tape }, { -0.02, 0.53, 0.86, 0.5, 0.44, "#b98a58" }, { -0.02, 0.53, 0.87, 0.1, 0.46, tape } })
end
local function feed(c: string): Thing
	return thing({ { -0.2, 0, 0.84, 0.58, 0.36, c }, { -0.2, 0.3, 0.6, 0.59, 0.38, "#f4f5f5" }, { 0.36, 0, 0.16, 0.44, 0.44, "#3d85c6", "Cyl" }, { 0.36, 0.1, 0.34, 0.24, 0.24, "#d9e04a", "Ball" } })
end
local function film(c: string): Thing
	return thing({ { 0, 0, 0.3, 0.9, 0.34, "#39424a" }, { 0, 0.3, 0.9, 0.34, 0.34, c, "Cyl" }, { 0, 0.9, 1, 0.5, 0.36, "#39424a" } })
end

-- Each shop's things, in the order they stand along the window (again from the first when it's wide).
local WARES: { [string]: { Thing } } = {
	coffee = { CUPS, CAKE, CUPS, PIE },
	donut = { donuts("#f27fb2", "#7fd0e8"), donuts("#f4d35e", "#f27fb2"), donuts("#b98bdc", "#f7f7f5") },
	pizza = { PIZZA, PIZZA_BOXES },
	burger = { BURGER, shake("#f2a7c3") },
	icecream = { cone("#f7b2c8"), cone("#a8dcc0"), cone("#8a5a3c"), cone("#fbf3d0") },
	diner = { shake("#f2a7c3"), PIE, shake("#8a5a3c"), BURGER },
	market = { crate("#d8342c", "#e24a35"), crate("#f29a2e", "#f5ae3c"), crate("#6fb43f", "#84c552"), crate("#f4d23c", "#f7dc58") },
	tires = { TYRES, can("#2f6fb0", "#f4f5f5"), TYRES },
	parts = { ENGINE, boxes("#c7362c", "#2f6fb0", "#f2b632"), DISC, can("#f2b632", "#2b3136") },
	lube = { can("#f2b632", "#2b3136"), can("#2f6fb0", "#f4f5f5"), can("#c7362c", "#f4f5f5") },
	garage = { TOOLBOX, TYRES, can("#c7362c", "#f4f5f5") },
	brakes = { DISC, boxes("#c7362c", "#39424a", "#c7362c"), DISC },
	muffler = { PIPES, can("#39424a", "#f2b632"), PIPES },
	engines = { ENGINE, TOOLBOX, ENGINE },
	racefab = { ENGINE, TYRES, PIPES },
	dynolab = { ENGINE, DISC, can("#2f6fb0", "#f4f5f5") },
	tuner = { TYRES, ENGINE, PIPES },
	bodyshop = { can("#c7362c", "#f4f5f5"), can("#2f8fd0", "#f4f5f5"), can("#f2b632", "#f4f5f5"), can("#5fae3c", "#f4f5f5") },
	wraps = { film("#8e44c9"), film("#1fb5c9"), film("#f2872e") },
	arcade = { prize("#f27fb2", "#f7b2d0"), prize("#4fb3e8", "#8fd0f2"), prize("#f2b632", "#f7d274"), prize("#7bc44f", "#a6dc82") },
	bowling = { pins("#3a4fb8"), pins("#1f8f7a") },
	postoffice = { parcel("#c49a68", "#2f6fb0"), parcel("#d3ab78", "#c7362c") },
	vet = { feed("#e2703a"), feed("#4a9d5b") },
	library = { books("#8e3b46", "#2e5266", "#c9a227", "#3f7f6b"), books("#2e5266", "#6e8b3d", "#a44a3f", "#c9a227") },
}

-- What a building (its model id) puts in its street windows; nil for none.
function ShopWindows.of(id: string?): { Thing }?
	local base = if id then string.match(id, "^([%a_]+)") else nil
	return if base then WARES[base] else nil
end
ShopWindows.WARES = WARES

return ShopWindows
