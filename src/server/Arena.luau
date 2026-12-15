--!strict
-- Meridian Arena's server side (shared/Arena; client/Arena draws the building, client/ArenaGame
-- the game):
--   - the snack stands round the concourse hand out a free treat (server/HubProps' hold: a hot
--     dog, a slice, popcorn, nachos, a cone, a soda), from an E prompt at each counter. No rewards,
--     nothing saved, like the Hub's stalls.
--   - the courtside section's seats (shared/Arena.isOpen) are real seats: E to sit and watch.
--   - the league table (shared/HoopsLeague) worked out here a game at a time, for the screens:
--     workspace attribute HoopsTable (JSON { day, rows = { { team, w, l } } }).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local A = require(Shared:WaitForChild("Arena")) :: any
local League = require(Shared:WaitForChild("HoopsLeague")) :: any
local HubProps = require(script.Parent:WaitForChild("HubProps")) :: any

local Arena = {}

local PLACE = CFrame.new(A.PLACE.x, A.PLACE.y, A.PLACE.z) * CFrame.Angles(0, A.PLACE.yaw, 0)
-- What each stand hands over (server/HubProps' treat kinds), and the prompt's words.
local TREATS: { [string]: { string } } = {
	snackbar = { "hotdog", "Free Hot Dog" },
	dogs = { "hotdog", "Free Hot Dog" },
	pizza = { "pizza", "Free Pizza Slice" },
	fries = { "snack", "Free Fries" },
	popcorn = { "popcorn", "Free Popcorn" },
	nachos = { "nachos", "Free Nachos" },
	icecream = { "icecream", "Free Ice Cream" },
	drinks = { "soda", "Free Soda" },
}
local GAP = 0.8
local last: { [Player]: number } = {}

local function anchor(parent: Instance, name: string, cf: CFrame, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function build(folder: Folder)
	-- A prompt at each food counter.
	for _, s in A.STANDS do
		local t = TREATS[s.id]
		if t then
			local yaw = math.atan2(s.nx, s.nz)
			local cf = PLACE * CFrame.new(s.x + s.nx * 0.8, 4, s.z + s.nz * 0.8) * CFrame.Angles(0, yaw, 0)
			local p = anchor(folder, `Stand {s.id}`, cf, Vector3.new(s.w - 2, 2, 1))
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = t[2]
			prompt.ObjectText = s.name
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt.HoldDuration = 0
			prompt:SetAttribute("ArenaTreat", t[1])
			prompt.Parent = p
		end
	end
	-- The courtside section's seats: real seats, E to sit (walking past never sits you).
	for _, st in A.seats() do
		if st.open then
			local yaw = math.atan2(-st.nx, -st.nz) -- facing the court
			local seat = Instance.new("Seat")
			seat.Name = "ArenaSeat"
			seat.Anchored = true
			seat.CanCollide = false
			seat.CanTouch = false
			seat.Transparency = 1
			seat.Size = Vector3.new(1.8, 0.4, 1.8)
			seat.CFrame = PLACE * CFrame.new(st.x, st.y - 0.2, st.z) * CFrame.Angles(0, yaw, 0)
			seat.Parent = folder
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Sit"
			prompt.ObjectText = "Courtside"
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.MaxActivationDistance = 6
			prompt.RequiresLineOfSight = false
			prompt.HoldDuration = 0
			prompt:SetAttribute("ArenaSeat", true)
			prompt.Parent = seat
			seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				prompt.Enabled = seat.Occupant == nil
			end)
		end
	end
end

local function sit(player: Player, seat: Seat)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (humanoid and root) or humanoid.Health <= 0 or humanoid.SeatPart or seat.Occupant then
		return
	end
	if (root.Position - seat.Position).Magnitude > 10 then
		return
	end
	seat:Sit(humanoid)
end

-- The league table, kept up to date: each day's games worked out one at a time (a few ms each).
local function table_(): ()
	local shown = -1
	while true do
		local now = workspace:GetServerTimeNow()
		local day = League.dayOf(now)
		local season = math.floor(day / League.SEASON_DAYS)
		local d = day - season * League.SEASON_DAYS
		-- Days whose games are over: today's only once it's well past its game.
		local played = math.min(d, League.REGULAR_DAYS)
		if d < League.REGULAR_DAYS and League.into(now) > League.TIP + 900 then
			played = d + 1
		end
		local key = season * 100 + played
		if key ~= shown then
			for k = 0, played - 1 do
				for _, g in League.gamesOn(season * League.SEASON_DAYS + k) do
					League.result(g)
					task.wait()
				end
			end
			local rows = {}
			for _, r in League.standings(season, played) do
				table.insert(rows, { r.team, r.w, r.l })
			end
			workspace:SetAttribute("HoopsTable", HttpService:JSONEncode({ day = day, played = played, rows = rows }))
			shown = key
		end
		task.wait(20)
	end
end

function Arena.start()
	local folder = Instance.new("Folder")
	folder.Name = "MeridianArena"
	folder.Parent = workspace
	build(folder)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if not prompt:IsDescendantOf(folder) then
			return
		end
		if player:GetAttribute("Driving") == true then
			return
		end
		local t = os.clock()
		if t - (last[player] or 0) < GAP then
			return
		end
		last[player] = t
		local treat = prompt:GetAttribute("ArenaTreat")
		if typeof(treat) == "string" then
			HubProps.hold(player, treat)
		elseif prompt:GetAttribute("ArenaSeat") then
			local seat = prompt.Parent
			if seat and seat:IsA("Seat") then
				sit(player, seat)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		last[player] = nil
	end)
	task.spawn(table_)
end

return Arena
