--!strict
-- What shows a player's crew to everyone: its emblem and tag over their head (and over their car, as
-- every title: shared/HeadTitles), the title an HQ prize gave them, and crew colours on their cars
-- (shared/CrewPaint).

local roblox: any = (getfenv(1) :: any).game
local Shared: any = if roblox then roblox:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local CrewPaint = (if Shared then require(Shared:WaitForChild("CrewPaint")) else (require :: any)("../shared/CrewPaint")) :: any
local HeadTitles: any = if Shared then require(Shared:WaitForChild("HeadTitles")) else nil

local CrewTags = {}
CrewTags.__index = CrewTags

export type Deps = {
	towns: any,
	store: any,
	save: (userId: number) -> (),
}

function CrewTags.new(deps: Deps): any
	return setmetatable({ deps = deps, last = {} :: { [number]: any } }, CrewTags)
end

-- ---- Over their head ----------------------------------------------------------------------------

-- The outline a crew colour reads against: the same hue, nearly black.
local function dark(hex: string): Color3
	local h, s = Color3.fromHex(hex):ToHSV()
	return Color3.fromHSV(h, s, 0.16)
end
-- And the words: the crew colour, light enough to read on that.
local function bright(hex: string): Color3
	local h, s, v = Color3.fromHex(hex):ToHSV()
	return Color3.fromHSV(h, math.min(s, 0.62), math.max(v, 0.98))
end

local function line(head: Instance, name: string, text: string?, color: string)
	local gui = head:FindFirstChild(name) :: BillboardGui?
	if not text then
		if gui then
			gui:Destroy()
		end
		return
	end
	local label: TextLabel
	if gui then
		label = gui:FindFirstChild("Label") :: TextLabel
	else
		local g = Instance.new("BillboardGui")
		g.Name = name
		g.LightInfluence = 0
		g.AlwaysOnTop = false
		label = Instance.new("TextLabel")
		label.Name = "Label"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.LuckiestGuy
		label.TextScaled = true
		label.TextStrokeTransparency = 0
		label.Text = text
		label.Parent = g
		g.Parent = head
	end
	label.Text = text
	label.TextColor3 = bright(color)
	label.TextStrokeColor3 = dark(color)
end

-- crew: { id, tag, emblem, color } or nil; title: theirs from the HQ prizes, or nil. Called when
-- either may have changed, and for each new character.
function CrewTags.show(self: any, player: Player, crew: any?, title: string?)
	self.last[player.UserId] = { crew = crew, title = title }
	-- (For the garage's Crew colours card: client/PaintShop.)
	player:SetAttribute("CrewLook", if crew then `{crew.emblem}|{crew.color}|{crew.tag}` else nil)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	line(head, "CrewTag", if crew then `{crew.emblem} {crew.tag}` else nil, if crew then crew.color else "#ffffff")
	line(head, "CrewTitle", if title then `🏠 {title}` else nil, if crew then crew.color else "#ffd54f")
	if HeadTitles then
		pcall(HeadTitles.stack, head)
	end
end

-- A new character: the same again.
function CrewTags.again(self: any, player: Player)
	local was = self.last[player.UserId]
	if was then
		self:show(player, was.crew, was.title)
	end
end

function CrewTags.forget(self: any, userId: number)
	self.last[userId] = nil
end

-- ---- On their cars ------------------------------------------------------------------------------

local function write(self: any, userId: number, change: ({ any }) -> { any }?): boolean
	return self.deps.towns:_with(userId, function(st: any)
		local cars = change(st.cars or {})
		if cars then
			self.deps.store.useGame.setState({ cars = cars })
		end
		return cars ~= nil
	end) == true
end

-- Crew colours on one car, or off it.
function CrewTags.dress(self: any, userId: number, crew: any?, uid: any, on: boolean): (boolean, string?)
	if not self.deps.towns:isOpen(userId) then
		return false, "try again"
	elseif on and not crew then
		return false, "no crew"
	end
	local done = write(self, userId, function(cars)
		for i, car in cars do
			if car.uid == uid then
				local out = table.clone(cars)
				out[i] = if on then CrewPaint.put(car, crew) else CrewPaint.off(car)
				return out
			end
		end
		return nil
	end)
	if not done then
		return false, "no car"
	end
	self.deps.save(userId)
	return true, nil
end

-- Their crew may have changed: its look on their cars follows.
function CrewTags.sync(self: any, userId: number, crew: any?)
	if not self.deps.towns:isOpen(userId) then
		return
	end
	if write(self, userId, function(cars)
		return CrewPaint.sync(cars, crew)
	end) then
		self.deps.save(userId)
	end
end

-- A garage job just ran (init.server's Act): `before` the cars as they were. True when it changed them.
function CrewTags.after(self: any, userId: number, before: { any }): boolean
	return write(self, userId, function(cars)
		return CrewPaint.after(before, cars)
	end)
end

return CrewTags
