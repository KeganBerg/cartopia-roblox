--!strict
-- Every player's event trophy and title over their head (server/Events sets the attributes
-- "EventTrophy", "kind:grade", and "EventTitle"): the title as a line in the head stack
-- (shared/HeadTitles "EventTitle") and the trophy, animated, floating over the whole stack
-- ("EventTrophy"). Drawn here, on each client, so the trophy can play its frames.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TrophyPic = require(script.Parent.TrophyPic)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local HeadTitles = require(Shared:WaitForChild("HeadTitles")) :: any

local EventBadges = {}

local function clear(head: Instance)
	for _, n in { "EventTitle", "EventTrophy" } do
		local g = head:FindFirstChild(n)
		if g then
			g:Destroy()
		end
	end
end

-- Puts this player's trophy and title on their head (or takes them off).
function EventBadges.draw(p: Player)
	local char = p.Character
	local head = char and char:FindFirstChild("Head")
	if not head then
		return
	end
	clear(head)
	local trophy = p:GetAttribute("EventTrophy")
	local title = p:GetAttribute("EventTitle")
	local kind = TrophyPic.parse(trophy)
	local light = TrophyPic.colors(kind or "void")
	if type(title) == "string" and title ~= "" then
		local g = Instance.new("BillboardGui")
		g.Name = "EventTitle"
		g.LightInfluence = 0
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.LuckiestGuy
		t.TextScaled = true
		t.Text = string.upper(title)
		t.TextColor3 = Color3.fromHex(light)
		t.TextStrokeColor3 = Color3.fromHex("#14213d")
		t.TextStrokeTransparency = 0
		t.Parent = g
		g.Parent = head
	end
	if kind then
		local g = Instance.new("BillboardGui")
		g.Name = "EventTrophy"
		g.LightInfluence = 0
		g.Size = UDim2.fromScale(HeadTitles.TOP_SIZE, HeadTitles.TOP_SIZE)
		local pic = TrophyPic.fromId(g, trophy, 100, UDim2.fromScale(0.5, 0.5))
		if pic then
			pic.Size = UDim2.fromScale(1, 1)
		end
		g.Parent = head
	end
	HeadTitles.stack(head)
end

function EventBadges.start()
	local function watch(p: Player)
		local function redraw()
			task.defer(EventBadges.draw, p)
		end
		p:GetAttributeChangedSignal("EventTrophy"):Connect(redraw)
		p:GetAttributeChangedSignal("EventTitle"):Connect(redraw)
		p.CharacterAdded:Connect(function(char: Model)
			char:WaitForChild("Head", 20)
			redraw()
		end)
		if p.Character then
			redraw()
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
end

return EventBadges
