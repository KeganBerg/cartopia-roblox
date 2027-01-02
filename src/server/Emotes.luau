--!strict
-- Who's waving, cheering or sat on the floor, for everyone's screen to draw (client/Emotes, client/AvatarMotion).
-- Looks only: it's their "Emote" attribute, "wave#12" (the number tells one wave from the next).
--
--   Emote  RemoteEvent
--     client -> server: (what, number); what is "" as they get up

local Emotes = {}

Emotes.KNOWN = { wave = true, cheer = true, sit = true } -- as shared/AvatarEmote has them

local EACH, SPARE = 0.5, 5 -- one each so many seconds, with a few in hand
export type Purse = { left: number, at: number }

function Emotes.purse(now: number): Purse
	return { left = SPARE, at = now }
end

-- What they sent, as it's kept (nil: not one, or too many).
function Emotes.take(purse: Purse, now: number, what: unknown, n: unknown): string?
	purse.left = math.min(SPARE, purse.left + (now - purse.at) / EACH)
	purse.at = now
	if purse.left < 1 then
		return nil
	end
	purse.left -= 1
	if what == "" then
		return ""
	end
	-- (Not a number fails every comparison.)
	if type(what) ~= "string" or not Emotes.KNOWN[what] or type(n) ~= "number" or not (n >= 0 and n < 1000) then
		return nil
	end
	return `{what}#{math.floor(n)}`
end

function Emotes.start(remotes: Instance)
	local event = Instance.new("RemoteEvent")
	event.Name = "Emote"
	event.Parent = remotes
	local purses: { [Player]: Purse } = {}
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		purses[player] = nil
	end)
	event.OnServerEvent:Connect(function(player: Player, what: unknown, n: unknown)
		local now = os.clock()
		local purse = purses[player] or Emotes.purse(now)
		purses[player] = purse
		local told = Emotes.take(purse, now, what, n)
		if told then
			player:SetAttribute("Emote", told)
		end
	end)
end

return Emotes
