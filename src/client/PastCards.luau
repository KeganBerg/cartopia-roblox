--!strict
-- The vintage postcards of Velora in 1955 (shared/PastCards; client/Finds draws and counts them): cream
-- cards with a painted view on the front and a stamp and an address on the back, standing up and turning.
-- They're only there once this player's solved the 1955 mystery (shared/PastMarks "home"), and so is
-- the counter; tapping it opens the album (client/Panels/Postcards), which keeps the ones found.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Set = require(Shared:WaitForChild("PastCards")) :: any
local Marks = require(Shared:WaitForChild("PastMarks")) :: any
local Finds = require(script.Parent.Finds) :: any
local Ui = require(script.Parent.Ui)

local hex = Color3.fromHex
local CREAM, INK = "#fbf2dc", "#4a3a2c"

-- ---- The views ----------------------------------------------------------------------------------
--
-- Each is painted with plain rounds and blocks on a card 300 x 200: its sky (top, bottom), its words
-- along the foot, and { x, y, w, h, colour, corner radius, turn }.

type Shape = { any }
type View = { sky: { string }, words: string, ink: string, draw: { Shape } }

-- A row of lit windows.
local function lights(out: { Shape }, x: number, y: number, nx: number, ny: number, dx: number, dy: number, w: number, h: number, c: string)
	for i = 0, nx - 1 do
		for k = 0, ny - 1 do
			table.insert(out, { x + i * dx, y + k * dy, w, h, if (i * 7 + k * 5) % 4 == 3 then "#5a4a5c" else c, 1 } :: Shape)
		end
	end
end
local function painted(base: { Shape }, more: ({ Shape }) -> ()): { Shape }
	more(base)
	return base
end

local VIEWS: { [string]: View } = {
	city = { sky = { "#3b3f7a", "#f0a07a" }, words = "MAIN STREET", ink = "#ffe9b8", draw = painted({ { 214, 26, 34, 34, "#ffe9b8", 17 }, { 0, 72, 62, 110, "#8a4a4a" }, { 58, 50, 60, 130, "#5d3f5c" }, { 186, 58, 56, 122, "#6b4560" }, { 238, 78, 62, 104, "#94504a" }, { 112, 132, 78, 60, "#3b3646" }, { 148, 136, 5, 12, "#f2cf6a" }, { 148, 154, 5, 14, "#f2cf6a" } }, function(o)
		lights(o, 10, 84, 3, 3, 16, 20, 9, 12, "#ffd98a")
		lights(o, 68, 62, 3, 4, 16, 20, 9, 12, "#ffd98a")
		lights(o, 196, 70, 3, 4, 15, 20, 9, 12, "#ffd98a")
		lights(o, 248, 90, 3, 3, 16, 20, 9, 12, "#ffd98a")
	end) },
	hotel = { sky = { "#2c3568", "#c97a8a" }, words = "HOTEL VELORA", ink = "#ffe0c0", draw = painted({ { 88, 24, 124, 160, "#a8583f" }, { 80, 18, 140, 12, "#efe0c4", 3 }, { 132, 122, 36, 60, "#4a2a30", 4 }, { 120, 114, 60, 10, "#d8423a", 3 }, { 218, 40, 20, 92, "#d8423a", 6 }, { 224, 48, 8, 76, "#ffe3a0", 4 } }, function(o)
		lights(o, 100, 38, 5, 3, 22, 25, 12, 16, "#ffdf98")
	end) },
	hat = { sky = { "#2f7a6d", "#f6e0b8" }, words = "PEARL'S HATS", ink = "#fff1d8", draw = { { 146, 104, 8, 52, "#6b4a30", 3 }, { 112, 148, 76, 10, "#6b4a30", 5 }, { 74, 88, 152, 22, "#c8527a", 11 }, { 104, 36, 92, 66, "#d8638a", 26 }, { 104, 76, 92, 14, "#5a2438" }, { 176, 48, 26, 40, "#fff1d8", 12, 22 }, { 190, 38, 18, 34, "#f2b84a", 9, 34 }, { 164, 70, 24, 24, "#f7f1e4", 12 }, { 171, 77, 10, 10, "#f2b84a", 5 } } },
	soda = { sky = { "#e0607a", "#ffe2cc" }, words = "SODA FOUNTAIN", ink = "#fff6e0", draw = { { 180, 6, 7, 70, "#ffffff", 3, 14 }, { 122, 24, 56, 50, "#fff4ea", 24 }, { 108, 40, 48, 40, "#ffd0dc", 20 }, { 144, 40, 48, 40, "#fff4ea", 20 }, { 142, 10, 20, 20, "#d8232a", 10 }, { 112, 66, 76, 74, "#f58aa4", 10 }, { 120, 72, 10, 58, "#ffc2d0", 5 }, { 144, 138, 12, 14, "#e2f0f2", 2 }, { 122, 150, 56, 8, "#e2f0f2", 4 }, { 104, 62, 92, 8, "#e2f0f2", 4 }, { 36, 40, 26, 26, "#ffffff", 13 }, { 58, 78, 14, 14, "#ffffff", 7 }, { 238, 60, 20, 20, "#ffffff", 10 }, { 226, 98, 12, 12, "#ffffff", 6 } } },
	bijou = { sky = { "#2a2050", "#b04a6a" }, words = "THE BIJOU", ink = "#ffe07a", draw = painted({ { 66, 40, 168, 120, "#7a3040" }, { 132, 8, 36, 92, "#d8423a", 8 }, { 139, 15, 22, 78, "#ffcf6a", 5 }, { 146, 22, 8, 64, "#d8423a", 3 }, { 54, 88, 192, 32, "#f7f1e0", 5 }, { 68, 97, 164, 5, "#3a342e", 1 }, { 88, 107, 124, 5, "#d8423a", 1 }, { 112, 122, 76, 38, "#ffdf98" }, { 148, 122, 4, 38, "#7a3040" } }, function(o)
		for i = 0, 12 do
			table.insert(o, { 57 + i * 15, 82, 7, 7, "#ffe9a8", 4 } :: Shape)
		end
	end) },
	music = { sky = { "#7a3a8c", "#f08aa0" }, words = "VELORA SOUND", ink = "#fff1c9", draw = { { 90, 14, 136, 136, "#1f1a26", 68 }, { 104, 28, 108, 108, "#2d2636", 54 }, { 118, 42, 80, 80, "#1f1a26", 40 }, { 134, 58, 48, 48, "#f2b84a", 24 }, { 153, 77, 10, 10, "#fff6e0", 5 }, { 216, 20, 8, 84, "#d9d2c4", 4, 24 }, { 188, 92, 24, 12, "#efe7d6", 3, 24 } } },
	film = { sky = { "#1f2550", "#6a4a8c" }, words = "NOW SHOWING", ink = "#ffe07a", draw = { { 70, 24, 160, 104, "#2a2438", 6 }, { 80, 34, 140, 84, "#f7f1e0", 3 }, { 166, 44, 32, 32, "#ffcf6a", 16 }, { 80, 94, 140, 24, "#7d8aa8" }, { 98, 80, 40, 30, "#59668a", 4 }, { 88, 128, 8, 50, "#2a2438" }, { 204, 128, 8, 50, "#2a2438" }, { 30, 134, 54, 18, "#c8372d", 8 }, { 40, 124, 32, 16, "#c8372d", 8 }, { 214, 136, 54, 18, "#2f8f9c", 8 }, { 224, 126, 32, 16, "#2f8f9c", 8 } } },
	square = { sky = { "#5aa0c8", "#f6e2b0" }, words = "THE SQUARE", ink = "#fff6d8", draw = { { 28, 44, 70, 70, "#4f8a45", 35 }, { 58, 100, 10, 50, "#6b4a30" }, { 204, 40, 74, 74, "#5f9a4c", 37 }, { 236, 100, 10, 50, "#6b4a30" }, { 0, 134, 300, 60, "#7fae58" }, { 84, 136, 132, 24, "#e8dcc4", 12 }, { 94, 134, 112, 16, "#8fd0e0", 8 }, { 142, 84, 16, 54, "#e8dcc4", 4 }, { 116, 92, 68, 12, "#e8dcc4", 6 }, { 122, 88, 56, 8, "#8fd0e0", 4 }, { 146, 50, 8, 38, "#cfeef6", 4 }, { 134, 60, 6, 28, "#cfeef6", 3, -18 }, { 160, 60, 6, 28, "#cfeef6", 3, 18 } } },
	tree = { sky = { "#f2c078", "#fbe8c0" }, words = "GROW WITH US", ink = "#fff6d8", draw = { { 206, 28, 44, 44, "#fff3cc", 22 }, { 0, 126, 300, 70, "#7fae58" }, { 143, 70, 14, 78, "#7a5236", 4 }, { 104, 34, 60, 56, "#4f8a45", 28 }, { 136, 28, 64, 60, "#5f9a4c", 30 }, { 120, 14, 58, 54, "#6fae56", 27 }, { 124, 140, 52, 12, "#6b4a30", 6 }, { 60, 104, 6, 42, "#c9a26b", 2 }, { 50, 98, 40, 24, "#efe0bd", 3 } } },
	car = { sky = { "#2f7d8c", "#f8d8a0" }, words = "THE TOMORROW", ink = "#fff3cc", draw = { { 0, 130, 300, 60, "#6b6e76" }, { 34, 104, 232, 32, "#3fb8b0", 14 }, { 96, 74, 100, 40, "#3fb8b0", 18 }, { 106, 80, 36, 24, "#d8f2f4", 8 }, { 148, 80, 38, 24, "#d8f2f4", 8 }, { 232, 82, 36, 26, "#3fb8b0", 8, 14 }, { 36, 118, 230, 6, "#f4f0e4", 3 }, { 64, 114, 42, 42, "#23232b", 21 }, { 75, 125, 20, 20, "#f4f0e4", 10 }, { 194, 114, 42, 42, "#23232b", 21 }, { 205, 125, 20, 20, "#f4f0e4", 10 }, { 32, 108, 14, 12, "#fff1b8", 6 } } },
	diner = { sky = { "#222a5a", "#8a4a8c" }, words = "STARLIGHT DINER", ink = "#a8fff0", draw = painted({ { 0, 146, 300, 50, "#3b3646" }, { 40, 74, 220, 80, "#c9d2d6", 16 }, { 40, 122, 220, 10, "#d8423a" }, { 40, 138, 220, 6, "#d8423a" }, { 34, 66, 232, 12, "#d8423a", 6 }, { 98, 26, 104, 30, "#1b2a4a", 6 }, { 106, 32, 88, 18, "#6dffe0", 9 }, { 146, 56, 8, 12, "#8d979c" }, { 138, 84, 24, 70, "#ffe3a0", 3 } }, function(o)
		for i = 0, 2 do
			table.insert(o, { 52 + i * 28, 86, 22, 28, "#ffe3a0", 3 } :: Shape)
			table.insert(o, { 170 + i * 28, 86, 22, 28, "#ffe3a0", 3 } :: Shape)
		end
	end) },
	mail = { sky = { "#6db0d8", "#e8f2ea" }, words = "BY AIR MAIL", ink = "#fff6e0", draw = { { 26, 36, 74, 24, "#ffffff", 12 }, { 48, 24, 38, 30, "#ffffff", 15 }, { 206, 96, 66, 20, "#ffffff", 10 }, { 226, 86, 32, 26, "#ffffff", 13 }, { 74, 74, 148, 26, "#e6ebee", 13 }, { 66, 52, 26, 40, "#d8423a", 6, -16 }, { 74, 86, 148, 5, "#d8423a", 2 }, { 126, 86, 44, 12, "#c2ccd2", 6, 14 }, { 196, 76, 14, 10, "#2f4f7a", 4 }, { 218, 62, 5, 50, "#8d979c", 2 } } },
	candy = { sky = { "#f08aa8", "#ffe6d8" }, words = "SWEET VELORA", ink = "#fff6e0", draw = { { 60, 46, 60, 60, "#d8423a", 30 }, { 72, 58, 36, 36, "#fff4e8", 18 }, { 82, 68, 16, 16, "#d8423a", 8 }, { 87, 104, 6, 56, "#f7f1e4", 3 }, { 176, 40, 74, 92, "#e2f4f6", 14 }, { 188, 30, 50, 14, "#d8423a", 5 }, { 184, 88, 18, 18, "#6dc9b0", 9 }, { 202, 96, 18, 18, "#f2b84a", 9 }, { 222, 88, 18, 18, "#c58bff", 9 }, { 184, 108, 18, 18, "#f2b84a", 9 }, { 204, 110, 18, 18, "#d8423a", 9 }, { 224, 108, 18, 18, "#6dc9b0", 9 }, { 194, 72, 18, 18, "#ff8fc0", 9 }, { 214, 76, 18, 18, "#6db8ff", 9 } } },
	phone = { sky = { "#e0a84a", "#fbe6b8" }, words = "NUMBER, PLEASE", ink = "#fff6d8", draw = { { 78, 32, 144, 28, "#23232b", 14 }, { 74, 36, 40, 40, "#23232b", 16 }, { 186, 36, 40, 40, "#23232b", 16 }, { 96, 84, 108, 66, "#23232b", 18 }, { 124, 60, 52, 34, "#23232b", 8 }, { 120, 84, 60, 60, "#f7f1e4", 30 }, { 136, 100, 28, 28, "#c8372d", 14 }, { 146, 88, 8, 8, "#23232b", 4 }, { 163, 97, 8, 8, "#23232b", 4 }, { 168, 113, 8, 8, "#23232b", 4 }, { 129, 97, 8, 8, "#23232b", 4 }, { 124, 113, 8, 8, "#23232b", 4 }, { 133, 129, 8, 8, "#23232b", 4 }, { 159, 129, 8, 8, "#23232b", 4 } } },
	news = { sky = { "#8a4034", "#e8b48a" }, words = "THE VELORA HERALD", ink = "#fff1d8", draw = { { 84, 18, 132, 138, "#e8dcc4", 3, 5 }, { 80, 16, 132, 138, "#fbf6e8", 3, -4 }, { 90, 26, 110, 18, "#3a342e", 2, -4 }, { 92, 52, 58, 46, "#8d8578", 2, -4 }, { 156, 50, 42, 5, "#a89e8c", 2, -4 }, { 157, 60, 42, 5, "#a89e8c", 2, -4 }, { 158, 70, 42, 5, "#a89e8c", 2, -4 }, { 159, 80, 42, 5, "#a89e8c", 2, -4 }, { 96, 108, 104, 5, "#a89e8c", 2, -4 }, { 97, 118, 104, 5, "#a89e8c", 2, -4 }, { 98, 128, 104, 5, "#a89e8c", 2, -4 } } },
	house = { sky = { "#8ec0d8", "#fbe8c4" }, words = "HOME SWEET HOME", ink = "#fff6d8", draw = { { 0, 126, 300, 70, "#7fae58" }, { 126, 22, 90, 90, "#6b4a44", 6, 45 }, { 98, 74, 146, 70, "#f2d9a0" }, { 158, 98, 26, 46, "#2f6f73", 3 }, { 112, 92, 30, 26, "#d8f2f4", 3 }, { 200, 92, 30, 26, "#d8f2f4", 3 }, { 126, 92, 2, 26, "#fbf7ec" }, { 214, 92, 2, 26, "#fbf7ec" }, { 22, 66, 58, 58, "#4f8a45", 29 }, { 46, 116, 9, 34, "#6b4a30" }, { 0, 140, 90, 5, "#fbf7ec" }, { 8, 130, 6, 24, "#fbf7ec", 2 }, { 28, 130, 6, 24, "#fbf7ec", 2 }, { 66, 130, 6, 24, "#fbf7ec", 2 } } },
	tower = { sky = { "#f0986a", "#fbe0b0" }, words = "WATER TOWER", ink = "#fff1d0", draw = { { 212, 88, 40, 40, "#fff0c0", 20 }, { 0, 132, 300, 60, "#6f9a50" }, { 108, 22, 84, 56, "#f4f0e4", 16 }, { 120, 12, 60, 24, "#c8d0d4", 12 }, { 108, 44, 84, 10, "#2f6f9c" }, { 100, 74, 100, 7, "#8d979c", 3 }, { 116, 78, 6, 74, "#e6e0d0", 2, 5 }, { 178, 78, 6, 74, "#e6e0d0", 2, -5 }, { 146, 78, 8, 72, "#d8d2c2", 2 }, { 110, 108, 80, 5, "#d8d2c2", 2 } } },
	radio = { sky = { "#232a5c", "#d07a8a" }, words = "VLRA 55", ink = "#ffd9c0", draw = { { 0, 136, 300, 60, "#3a4a44" }, { 144, 40, 12, 110, "#c8372d", 2 }, { 147, 54, 6, 12, "#f7f1e4" }, { 147, 76, 6, 14, "#f7f1e4" }, { 147, 104, 6, 14, "#f7f1e4" }, { 143, 34, 14, 14, "#ff6a5a", 7 }, { 166, 33, 5, 18, "#ffd9a0", 3 }, { 178, 26, 5, 32, "#ffd9a0", 3 }, { 190, 19, 5, 46, "#ffd9a0", 3 }, { 129, 33, 5, 18, "#ffd9a0", 3 }, { 117, 26, 5, 32, "#ffd9a0", 3 }, { 105, 19, 5, 46, "#ffd9a0", 3 }, { 186, 114, 78, 36, "#efe6d2", 10 }, { 194, 124, 18, 14, "#ffe3a0", 2 }, { 218, 124, 18, 14, "#ffe3a0", 2 }, { 186, 142, 78, 5, "#2f7d8c" } } },
	barn = { sky = { "#e88a5a", "#fbe0a8" }, words = "DOWN ON THE FARM", ink = "#fff1c9", draw = { { 40, 40, 40, 40, "#fff0c0", 20 }, { 0, 130, 300, 66, "#c9a24a" }, { 141, 34, 72, 72, "#7a2f28", 4, 45 }, { 116, 72, 122, 76, "#b03a30" }, { 156, 92, 42, 56, "#fbf2dc" }, { 160, 96, 34, 52, "#8a2c26" }, { 166, 56, 22, 20, "#fbf2dc", 3 }, { 42, 120, 34, 26, "#e8c25a", 8 }, { 72, 126, 30, 22, "#d9b04a", 8 } } },
	cannery = { sky = { "#6a7a94", "#f0c090" }, words = "THE CANNERY", ink = "#fff1d0", draw = painted({ { 0, 138, 300, 60, "#5a6a74" }, { 50, 76, 170, 72, "#8a4a3a" }, { 44, 70, 182, 9, "#efe0c4", 3 }, { 226, 24, 24, 126, "#a05a44", 3 }, { 222, 18, 32, 9, "#efe0c4", 3 }, { 234, 0, 30, 18, "#e8e2dc", 9 }, { 256, -8, 30, 18, "#e8e2dc", 9 }, { 112, 112, 46, 36, "#4f6b66", 2 } }, function(o)
		lights(o, 62, 86, 6, 1, 26, 0, 16, 18, "#ffd98a")
	end) },
}

local function frame(parent: Instance, x: number, y: number, w: number, h: number, c: string, r: number?, turn: number?, z: number): Frame
	return Ui.new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = hex(c), BorderSizePixel = 0, Rotation = turn or 0, ZIndex = z, Parent = parent }, { if r then Ui.corner(r) else nil }) :: Frame
end

-- The front of the card `kind` in `parent`, `w` wide (and two thirds as tall), its corner at x, y.
local function face(parent: Instance, kind: string, x: number, y: number, w: number, z: number): Frame
	local v = VIEWS[kind]
	local k = w / 300
	local card = frame(parent, x, y, w, 200 * k, CREAM, 7 * k, nil, z)
	card.Name = "Postcard"
	local pic = frame(card, 9 * k, 9 * k, 282 * k, 182 * k, "#ffffff", 4 * k, nil, z)
	pic.ClipsDescendants = true
	Ui.gradient(v.sky[1], v.sky[2]).Parent = pic
	for i, s in v.draw do
		frame(pic, (s[1] - 9) * k, (s[2] - 9) * k, s[3] * k, s[4] * k, s[5], if s[6] then s[6] * k else nil, s[7], z + i)
	end
	if w < 120 then
		return card -- (too small to read: the counter's)
	end
	-- (Its words on a soft dark foot, so they read on any view.)
	local foot = frame(pic, 0, 128 * k, 282 * k, 54 * k, "#1c1622", nil, nil, z + #v.draw + 1)
	Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 0.35), NumberSequenceKeypoint.new(1, 0.2) }), Parent = foot })
	Ui.text({ Name = "Words", Text = v.words, TextSize = 27 * k, TextColor3 = hex(v.ink), Position = UDim2.fromOffset(4 * k, 146 * k), Size = UDim2.fromOffset(274 * k, 32 * k), Stroke = 0, ZIndex = z + #v.draw + 2, Parent = pic })
	return card
end

-- The back: "POST CARD", a line down the middle, a few written lines and the address, the stamp and
-- its postmark.
local function back(parent: Instance)
	local card = frame(parent, 0, 0, 300, 200, CREAM, 7, nil, 1)
	Ui.text({ Text = "POST CARD", TextSize = 20, TextColor3 = hex("#8a5a4a"), Position = UDim2.fromOffset(60, 10), Size = UDim2.fromOffset(180, 26), Stroke = 0, ZIndex = 2, Parent = card })
	frame(card, 149, 44, 2, 140, "#c9b48e", nil, nil, 2)
	for i, w in { 116, 104, 118, 96, 70 } do
		frame(card, 18, 52 + i * 19, w, 3, "#5f6f9a", 1, nil, 2)
	end
	for i, w in { 118, 118, 84 } do
		frame(card, 166, 100 + i * 22, w, 2, "#a89474", nil, nil, 2)
	end
	local stamp = frame(card, 236, 42, 48, 58, "#fffaf0", 3, nil, 2)
	frame(stamp, 4, 4, 40, 50, "#2f8f86", 2, nil, 3)
	Ui.text({ Text = "55", TextSize = 26, TextColor3 = hex("#fff1c9"), Position = UDim2.fromOffset(4, 6), Size = UDim2.fromOffset(40, 46), Stroke = 0, ZIndex = 4, Parent = stamp })
	for i = 0, 1 do
		local ring = frame(card, 192 + i * 7, 48 + i * 7, 48 - i * 14, 48 - i * 14, CREAM, 24, nil, 4)
		ring.BackgroundTransparency = 1
		Ui.stroke(2, hex(INK)).Parent = ring
	end
end

-- ---- In the world, and its picture for the counter and the album -------------------------------------

local W, H = 3.3, 2.2
local function surface(p: Part, side: Enum.NormalId): SurfaceGui
	return Ui.new("SurfaceGui", { Face = side, CanvasSize = Vector2.new(300, 200), SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, LightInfluence = 0.25, MaxDistance = 220, Parent = p }) :: SurfaceGui
end
local function postcard(m: Model, s: any): Part
	local p = Finds.part(m, "Postcard", Vector3.new(W, H, 0.09), CFrame.new(), hex(CREAM))
	p.Reflectance = 0
	face(surface(p, Enum.NormalId.Front), s.kind, 0, 0, 300, 1)
	back(surface(p, Enum.NormalId.Back))
	return p
end

local function picture(parent: Instance, size: number, at: UDim2, z: number): GuiObject
	local holder = Ui.new("Frame", { Name = "Card", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), Rotation = -6, ZIndex = z, Parent = parent }) :: Frame
	face(holder, "diner", size * 0.06, size * 0.207, size * 0.88, z)
	return holder
end

local Client = Finds.new({
	set = Set,
	name = "PastCards",
	on = "PastCardsOut",
	icon = "✉️",
	picture = picture,
	pill = "PostcardPill",
	panel = "postcards",
	light = hex("#ffe2a8"),
	sparkle = ColorSequence.new(hex("#fff6da"), hex("#ffc46b")),
	model = postcard,
})
Client.picture = picture
Client.face = face
Client.VIEWS = VIEWS

local start = Client.start
function Client.start()
	if not (require(Shared:WaitForChild("Past")) :: any).OPEN then
		return
	end
	local player = Players.LocalPlayer
	-- They're out only in 1955, and only once its mystery's solved.
	local function look()
		local solved = Marks.decode(player:GetAttribute("PastMarks")).home == true
		player:SetAttribute("PastCardsOut", solved and player:GetAttribute("InPast") == true)
	end
	for _, name in { "PastMarks", "InPast" } do
		player:GetAttributeChangedSignal(name):Connect(look)
	end
	look()
	start()
end

return Client
