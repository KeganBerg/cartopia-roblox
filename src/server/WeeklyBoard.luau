--!strict
-- A week's board and the title its top places wear, as the salt flats' Speed Trap (server/DesertSpeed)
-- and Eagle Leap (server/SnowLeap) keep them: the rows go in a StringValue, the title over each
-- player's head for as long as they're up there, each player's own best in an attribute.

local WeeklyBoard = {}

local EVERY = 45 -- seconds between looks at the week's list

-- attr: the player attribute (and name) of the title, in shared/HeadTitles.ORDER; best: the attribute
-- for their week's best; title, icon, color, stroke: how it reads; rows: how many on the board.
export type Config = { attr: string, best: string, title: string, icon: string, color: string, stroke: string, rows: number, label: string }

-- The title over the player's head while it's theirs.
local function showTitle(player: Player, on: boolean, cfg: Config)
	player:SetAttribute(cfg.attr, if on then cfg.title else nil)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = head:FindFirstChild(cfg.attr) :: BillboardGui?
	if not on then
		if gui then
			gui:Destroy()
		end
		return
	end
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = cfg.attr
		-- (Size, height and distance: HeadTitles.stack below.)
		g.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Text = `{cfg.icon} {string.upper(cfg.title)}`
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.LuckiestGuy
		label.TextScaled = true
		label.TextColor3 = Color3.fromHex(cfg.color)
		label.TextStrokeColor3 = Color3.fromHex(cfg.stroke)
		label.TextStrokeTransparency = 0
		label.Parent = g
		g.Parent = head
	end
	pcall(function()
		(require(game:GetService("ReplicatedStorage").Shared:WaitForChild("HeadTitles")) :: any).stack(head)
	end)
end

-- Keeps `board` and everyone's title and best up to date from server.stunts (server.legend(uid): whether
-- the title's theirs). Returns a look for right now, for when a best is beaten.
function WeeklyBoard.start(server: any, board: StringValue, cfg: Config): () -> ()
	local Players = game:GetService("Players")
	local HttpService = game:GetService("HttpService")

	local function refresh()
		local rows = {}
		for i, r in server.stunts:top() do
			if i <= cfg.rows then
				table.insert(rows, { name = r.name, score = r.points })
			end
		end
		board.Value = HttpService:JSONEncode(rows)
		for _, player in Players:GetPlayers() do
			local on = server:legend(player.UserId)
			if on ~= (player:GetAttribute(cfg.attr) ~= nil) then
				showTitle(player, on, cfg)
			end
			-- (A new week starts everyone's best over.)
			player:SetAttribute(cfg.best, server.stunts:best(player.UserId))
		end
	end
	local function welcome(player: Player)
		player.CharacterAdded:Connect(function()
			-- (A new head: the title goes back on it.)
			if player:GetAttribute(cfg.attr) then
				task.defer(showTitle, player, true, cfg)
			end
		end)
	end
	Players.PlayerAdded:Connect(welcome)
	for _, player in Players:GetPlayers() do
		welcome(player)
	end
	task.spawn(function()
		while true do
			local ok, err = pcall(refresh)
			if not ok then
				warn(`{cfg.label} board:`, err)
			end
			task.wait(EVERY)
		end
	end)
	return refresh
end

return WeeklyBoard
