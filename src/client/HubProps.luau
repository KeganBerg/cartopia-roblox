--!strict
-- The sound of using a hub prop (server/HubProps does the rest): a coin and a splash at the
-- fountain, a jingle shaking the big tree, a pop for a treat from a stall, a bump at a bin.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Sfx = require(script.Parent.Sounds.Sfx)

local HubProps = {}

local SOUNDS: { [string]: { string } } = {
	fountain = { "coin", "arcade-splash" },
	tree = { "arcade-ding" },
	cocoa = { "equip" },
	balloon = { "equip" },
	snack = { "equip" },
	bin = { "arcade-bump" },
}

-- The hub's prompts (sit, wish, tidy up...) are for people on foot: while you drive they stay
-- hidden, so E near a bench gets you out of the car instead of sitting the car on the bench.
-- A taken seat (Taken, set by server/HubProps) stays hidden too.
local seen: { [ProximityPrompt]: true } = {}

local function driving(): boolean
	return Players.LocalPlayer:GetAttribute("Driving") == true
end

local function refresh(prompt: ProximityPrompt)
	prompt.Enabled = not driving() and prompt:GetAttribute("Taken") ~= true
end

local function watch(prompt: ProximityPrompt)
	if seen[prompt] then
		return
	end
	seen[prompt] = true
	prompt:GetAttributeChangedSignal("Taken"):Connect(function()
		refresh(prompt)
	end)
	prompt.Destroying:Connect(function()
		seen[prompt] = nil
	end)
end

function HubProps.start()
	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
		if typeof(prompt:GetAttribute("HubProp")) == "string" then
			watch(prompt)
			refresh(prompt)
		end
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("Driving"):Connect(function()
		for prompt in seen do
			refresh(prompt)
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local kind = prompt:GetAttribute("HubProp")
		local list = typeof(kind) == "string" and SOUNDS[kind]
		if not list then
			return
		end
		Sfx.play(list[1])
		if list[2] then
			task.delay(0.45, function()
				Sfx.play(list[2])
			end)
		end
	end)
end

return HubProps
