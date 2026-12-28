--!strict
-- Snowcrest Peaks' Plough the Pass on the server (shared/SnowQuests, shared/SideQuests
-- "ploughpass"): hands over Snowcat 4, counts the drifts it's driven through (kept with their side
-- quests: a bit for each), and takes it back when they leave the resort.
--
--   Snowcat  RemoteFunction  client -> server: ()  climb in; returns true, or nil and why not
--                            ("quest", "race", "far", "soon", "car")
--   Player attributes: Rental = "snowcat" while they drive it (as server/IslandRentals' rides);
--   PloughDrifts, the drifts cleared; SnowcatAt, "x,y,z,yaw" where they climbed out of it (nil: it's
--   waiting at the depot).

local roblox: any = (getfenv(1) :: any).game
local SnowQuests = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SnowQuests"))
		else (require :: any)("../shared/SnowQuests")
) :: any
local Snow = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Snowcrest"))
		else (require :: any)("../shared/Snowcrest")
) :: any

local Server = {}

local QUEST = "ploughpass"
local COOLDOWN = 2 -- seconds between two climbs in

export type Opts = {
	sideQuests: any, -- server/SideQuests: progress[uid], loaded[uid], state[uid], mark(uid, key, value)
	rentals: any, -- server/IslandRentals: give, giveBack, driven, partOf
	rentalOpts: any,
}

-- The drifts a player has cleared (a bit each).
function Server.mask(sq: any, userId: number): number
	return ((sq.state[userId] or {})[SnowQuests.DRIFTS_KEY] or 0) :: number
end

-- A player at (x, z) at the snowcat's wheel: marks any drift they're ploughing. The new mask when
-- one went, else nil.
function Server.plough(sq: any, userId: number, x: number, z: number, fx: number?, fz: number?): number?
	if not sq.loaded[userId] or (sq.progress[userId] or {})[QUEST] ~= 2 then
		return nil
	end
	local before = Server.mask(sq, userId)
	local after = SnowQuests.clear(before, x, z, fx, fz)
	if after == before then
		return nil
	end
	sq:mark(userId, SnowQuests.DRIFTS_KEY, after)
	if after >= SnowQuests.ALL then
		sq:mark(userId, SnowQuests.DONE_KEY, 1)
	end
	return after
end

-- Whether a player on this step of the quest can climb in from (x, z): where it's parked, or at the
-- depot.
function Server.canClimb(step: number?, x: number, z: number, at: { number }?): (boolean, string?)
	if step ~= 1 and step ~= 2 then
		return false, "quest"
	end
	local d = SnowQuests.plough().cat
	local px, pz = d.x, d.z
	if at then
		px, pz = at[1], at[3]
	end
	local reach = SnowQuests.CAT_REACH + 6
	if (x - px) ^ 2 + (z - pz) ^ 2 > reach * reach then
		return false, "far"
	end
	return true, nil
end

function Server.parse(text: any): { number }?
	if type(text) ~= "string" then
		return nil
	end
	local out = {}
	for n in string.gmatch(text, "[^,]+") do
		table.insert(out, tonumber(n) or 0)
	end
	return if #out == 4 then out else nil
end

function Server.start(remotes: Instance, opts: Opts)
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local Catalog = require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Catalog")) :: any
	SnowQuests.register(Catalog)
	local sq, rentals = opts.sideQuests, opts.rentals

	-- Snowcat 4 built to drive: its pieces round a pivot on the ground under its middle, its name on
	-- both doors.
	local function build(): Model
		local m = Instance.new("Model")
		m.Name = "Car"
		for _, p in SnowQuests.catPieces() do
			local part = rentals.partOf(p)
			if p.text then
				local gui = Instance.new("SurfaceGui")
				gui.Name = "Name"
				gui.Face = Enum.NormalId.Front
				gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				gui.PixelsPerStud = 40
				gui.LightInfluence = 1
				local label = Instance.new("TextLabel")
				label.BackgroundTransparency = 1
				label.Size = UDim2.fromScale(1, 1)
				label.Font = Enum.Font.LuckiestGuy
				label.Text = p.text
				label.TextColor3 = Color3.fromHex(p.tc or "#ffffff")
				label.TextScaled = true
				local SignText = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SignText")) :: any
				SignText.sides(label)
				SignText.mark(label, "LuckiestGuy")
				label.Parent = gui
				gui.Parent = part
			end
			part.Parent = m
		end
		m.WorldPivot = CFrame.new()
		return m
	end
	local ride = table.clone(SnowQuests.RIDE)
	ride.make = build

	local function rootOf(player: Player): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end

	local fn = Instance.new("RemoteFunction")
	fn.Name = "Snowcat"
	fn.Parent = remotes
	local last: { [number]: number } = {}
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
	end)
	fn.OnServerInvoke = function(player: Player): (boolean?, string?)
		local root = rootOf(player)
		if not root or player:GetAttribute("Driving") == true then
			return nil, "car"
		end
		if opts.rentalOpts.racing(player) then
			return nil, "race"
		end
		local at = Server.parse(player:GetAttribute("SnowcatAt"))
		local ok, why = Server.canClimb((sq.progress[player.UserId] or {})[QUEST], root.Position.X, root.Position.Z, at)
		if not ok then
			return nil, why
		end
		local now = os.clock()
		if now - (last[player.UserId] or -math.huge) < COOLDOWN then
			return nil, "soon"
		end
		last[player.UserId] = now
		local d = SnowQuests.plough()
		local x, y, z, yaw = d.cat.x, d.cat.y, d.cat.z, d.yaw
		if at then
			x, y, z, yaw = at[1], at[2], at[3], at[4]
		end
		local from = Vector3.new(x, y, z)
		if not rentals.give(player, ride, CFrame.lookAt(from, from + Vector3.new(math.sin(yaw), 0, math.cos(yaw))), opts.rentalOpts) then
			return nil, "car"
		end
		player:SetAttribute("SnowcatAt", nil)
		return true, nil
	end

	-- Every tenth of a second: drifts under the blade; where it's left when they climb out; handed back
	-- once they've driven it out of the resort.
	local driving: { [Player]: { number } } = {}
	Players.PlayerRemoving:Connect(function(player: Player)
		driving[player] = nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			local id = player.UserId
			local step = (sq.progress[id] or {})[QUEST]
			local mask = if step == 2 then Server.mask(sq, id) else nil
			if player:GetAttribute("PloughDrifts") ~= mask then
				player:SetAttribute("PloughDrifts", mask)
			end
			local root = rootOf(player)
			local at = root ~= nil and rentals.driven(player) == "snowcat"
			if at and root then
				local p, look = root.Position, root.CFrame.LookVector
				if not Snow.near(p.X, p.Z, 120) then
					driving[player] = nil
					pcall(rentals.giveBack, player, opts.rentalOpts)
					continue
				end
				local flat = math.max(1e-3, math.sqrt(look.X * look.X + look.Z * look.Z))
				Server.plough(sq, id, p.X, p.Z, look.X / flat, look.Z / flat)
				-- (Parked on whatever's under them, turned the way they drove.)
				local humanoid = (root.Parent :: Instance):FindFirstChildOfClass("Humanoid")
				local up = if humanoid then humanoid.HipHeight + root.Size.Y / 2 else 3
				driving[player] = { p.X, p.Y - up, p.Z, math.atan2(look.X, look.Z) }
			elseif driving[player] then
				local was = driving[player]
				driving[player] = nil
				if step == 2 and player:GetAttribute("Driving") ~= true then
					player:SetAttribute("SnowcatAt", string.format("%.1f,%.2f,%.1f,%.3f", was[1], was[2], was[3], was[4]))
				end
			end
			if step ~= 2 and player:GetAttribute("SnowcatAt") ~= nil then
				player:SetAttribute("SnowcatAt", nil)
			end
		end
	end)
end

return Server
