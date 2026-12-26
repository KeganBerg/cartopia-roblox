--!strict
-- Roblox's chat window sits over the top-left of the screen, right on the level dial, the Menu
-- button and the coins (new-player tour, 2026-12-26), so it starts closed: Roblox's own chat icon in
-- the top bar, the HUD's CHAT button and the "/" key open it as ever. The two lines Roblox writes in
-- it on joining ("Chat '/?' or '/help' for a list of chat commands" and the translation note) are
-- left out, so they don't come up over the HUD either.
-- (Here, in ReplicatedFirst, as those lines arrive well under a second after joining.)
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

-- Opened on a computer it stands down the left side's middle, clear of the level dial and the coins
-- in the corner over it. (A phone's screen has no such room: there it stays where Roblox puts it.)
if not UserInputService.TouchEnabled then
	pcall(function()
		local window = TextChatService:WaitForChild("ChatWindowConfiguration", 30) :: any
		window.VerticalAlignment = Enum.VerticalAlignment.Center
	end)
end

-- How long the window is kept shut on joining: the chat may set itself up after us and open.
local SHUT_FOR = 4
-- The most seconds to wait for Roblox's chat to be there at all.
local GIVE_UP = 30

local TRANSLATION = "Roblox.ChatTranslation.ChatWindow.SystemMessage"

-- Once the player has written something, "/help" is theirs to read: nothing is left out any more.
local wrote = false

-- Whether this is one of the lines Roblox writes on joining. The welcome line has no name we know
-- of, but in every language it's a single line naming the "/?" command.
local function joinLine(m: TextChatMessage): boolean
	if wrote or m.TextSource then
		return false
	end
	if m.Metadata == TRANSLATION then
		return true
	end
	return string.find(m.Text, "/?", 1, true) ~= nil and string.find(m.Text, "\n", 1, true) == nil
end

TextChatService.OnIncomingMessage = function(m: TextChatMessage): TextChatMessageProperties?
	local source = m.TextSource
	local lp = Players.LocalPlayer
	if source and lp and source.UserId == lp.UserId then
		wrote = true
	end
	if not joinLine(m) then
		return nil
	end
	-- (A blank line isn't drawn at all: Studio, 2026-12-26.)
	local props = Instance.new("TextChatMessageProperties")
	props.Text = " "
	return props
end

task.spawn(function()
	local began = os.clock()
	local shutAt: number? = nil
	while os.clock() - began < GIVE_UP and not (shutAt and os.clock() - shutAt > SHUT_FOR) do
		-- (They're already chatting: leave it be.)
		if wrote then
			return
		end
		local ok = pcall(function()
			if shutAt == nil or StarterGui:GetCore("ChatActive") then
				StarterGui:SetCore("ChatActive", false)
			end
		end)
		if ok and not shutAt then
			shutAt = os.clock()
		end
		task.wait(0.25)
	end
end)
