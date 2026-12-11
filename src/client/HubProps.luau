--!strict
-- The sound of using a hub prop (server/HubProps does the rest): a coin and a splash at the
-- fountain, a jingle shaking the big tree, a pop for a treat from a stall, a bump at a bin.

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

function HubProps.start()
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
