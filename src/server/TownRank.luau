--!strict
-- Town Ranks on the server (the rules and the claim are shared/TownRanks, run in the player's own
-- town): keeps each player's rank in their "TownRank" attribute for everyone to read, and the Mayor's
-- title over the head of a Metropolis's owner (shared/HeadTitles "MayorTitle").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TownRanks = require(Shared:WaitForChild("TownRanks")) :: any
local HeadTitles = require(Shared:WaitForChild("HeadTitles")) :: any

local TownRank = {}

local function title(player: Player)
	local r = TownRanks.LIST[player:GetAttribute("TownRank") or 0]
	local words = r and r.title
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head or not words or head:FindFirstChild("MayorTitle") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "MayorTitle"
	-- (Size, height and distance: HeadTitles.stack.)
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Text = words
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.TextColor3 = Color3.fromHex("#c9a4ff")
	label.TextStrokeColor3 = Color3.fromHex("#1f0f45")
	label.TextStrokeTransparency = 0
	label.Parent = gui
	gui.Parent = head
	pcall(HeadTitles.stack, head)
end

-- Each time a player's town is sent to them (init.server push).
function TownRank.seen(player: Player, save: any)
	local rank = TownRanks.rank(save)
	if player:GetAttribute("TownRank") ~= rank then
		player:SetAttribute("TownRank", rank)
		title(player)
	end
end

local function watch(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		if character:WaitForChild("Head", 10) then
			title(player)
		end
	end)
	title(player)
end

function TownRank.start()
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		task.spawn(watch, p)
	end
end

return TownRank
