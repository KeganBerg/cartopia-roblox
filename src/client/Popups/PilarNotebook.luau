--!strict
-- Pilar Sorrel's notebook, at the camp in the Lost Valley (client/Serpent opens it): what's in the temple,
-- how to get in, and a hint for the room that's next.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Serpent = require(Shared:WaitForChild("Serpent")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any

local PilarNotebook = {}

local PAINT = "#148a5f" -- the Basilisk's own jade
local W, H = 600, 520
local INK = Color3.fromHex("#3a2a1a")
local saved: any = nil
local showing = false

local function page(parent: Instance, y: number, h: number, head: string, words: string, right: number?)
	local p = Ui.new("Frame", { Name = "Page", Position = UDim2.fromOffset(28, y), Size = UDim2.new(1, -56, 0, h), BackgroundColor3 = Color3.fromHex("#fbf1d6"), Parent = parent }, { Ui.corner(12), Ui.stroke(2, Color3.fromHex("#c9b27a")) })
	Ui.text({ Text = head, TextSize = 22, TextColor3 = Color3.fromHex("#2e7d57"), Stroke = 0, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -36, 0, 26), Parent = p })
	Ui.text({ Text = words, Body = true, TextSize = 20, TextColor3 = INK, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(18, 40), Size = UDim2.new(1, -36 - (right or 0), 1, -48), Parent = p })
end

function PilarNotebook.notebook(ctx: any, state: any?, done: (() -> ())?)
	local s = state or Serpent.decode(Players.LocalPlayer:GetAttribute("Serpent") :: string?)
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "Pilar's Notebook", 14, 30)
	local all = #Serpent.ROOMS
	-- What waits at the end: the very car, drawn from its own model.
	page(face, 60, 158, "The Stone Serpent", "Seven rooms, and the Basilisk waits at the end. It's yours if you can drive it out.", 230)
	local thumb = Kit.carThumb("basilisk", UDim2.fromOffset(212, 126), PAINT)
	thumb.Name = "Prize"
	thumb.AnchorPoint = Vector2.new(1, 0.5)
	thumb.Position = UDim2.new(1, -38, 0, 139)
	thumb.ZIndex = 5
	thumb.Parent = face
	page(face, 228, 100, "The way in", "The front door is a trick. Swing up the river on the vines to the serpent's mouth.")
	local r = Serpent.ROOMS[math.min(s.done + 1, all)]
	page(face, 338, 100, if s.done >= all then "The way out" else r.name, if s.done >= all then "You've beaten every room. Take the wheel!" else r.hint)
	local closed = false
	Kit.buttons(face, H - 62, { { text = "Close", kind = "grey", go = function()
		if not closed then
			closed = true
			Kit.dismiss(overlay)
			if done then
				done()
			end
		end
	end } })
end

function PilarNotebook.open()
	if not saved or showing then
		return
	end
	showing = true
	PilarNotebook.notebook(saved, nil, function()
		showing = false
	end)
end

function PilarNotebook.start(ctx: any)
	saved = ctx
end

return PilarNotebook
