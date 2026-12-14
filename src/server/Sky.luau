--!strict
-- The sky's pictures (Shared.Models.SkyImages, drawn by client/Horizon and client/SkyExtras) as the clients should ask
-- for them. As with the loading screen's (server/Splash), Open Cloud hands back a decal's id
-- for an uploaded picture rather than its image's: each is looked up when the server starts and
-- shared as a Workspace attribute Sky<id> = "rbxassetid://<image>".
--
-- The sky for the time it is now goes first (ahead of the 3D shapes), then the times nearest it.
-- A look-up Roblox turns away (a burst of InsertService loads at server start gets refused) is
-- tried again, more slowly each time, until it works: giving up after a few quick tries left every
-- face unresolved, and the clients drew a pitch-black sky for the server's whole life.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SkyImages = require(Shared:WaitForChild("Models"):WaitForChild("SkyImages")) :: any
local Insert = require(Shared:WaitForChild("Models"):WaitForChild("Insert")) :: any
local SkyPick = require(Shared:WaitForChild("SkyPick")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any

local Sky = {}

local queued: { [number]: boolean } = {}

local function resolve(id: number?, priority: string?)
	if not id or id == 0 or queued[id] then
		return
	end
	queued[id] = true
	task.spawn(function()
		local tries = 0
		while true do
			tries += 1
			local model, err = Insert.load(id, priority)
			if model then
				local decal = model:FindFirstChildWhichIsA("Decal", true)
				local texture = decal and decal.Texture
				model:Destroy()
				if texture and texture ~= "" then
					workspace:SetAttribute(`Sky{id}`, texture)
				else
					-- Not a decal: already an image's own id.
					workspace:SetAttribute(`Sky{id}`, `rbxassetid://{id}`)
				end
				return
			end
			if tries == 1 or tries % 5 == 0 then
				warn(`[Cartopia] Sky picture {id} didn't load (try {tries}): {err}`)
			end
			task.wait(SkyPick.retryAfter(tries))
		end
	end)
end

function Sky.start()
	local d = SkyPick.distance(clock.dayPhase(DateTime.now().UnixTimestampMillis))
	for i, step in SkyPick.order(SkyImages.steps, d) do
		-- Now's sky and the steps either side ahead of everything; the rest after the town.
		local priority = if i <= 3 then "first" else "normal"
		for _, face in SkyPick.FACES do
			resolve(step.faces[face], priority)
		end
	end
	-- The sky's extras (client/SkyExtras): the moon's phases, the northern lights, the season's fliers.
	for _, id in SkyImages.moon or {} do
		resolve(id)
	end
	resolve(SkyImages.aurora)
	for _, id in SkyImages.fliers or {} do
		resolve(id)
	end
end

return Sky
