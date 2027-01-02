--!nocheck
-- A stand-in R15 avatar for the tools here: Roblox's default blocky body with hair, plain parts and
-- attachments (no joints), at a share of its size.

local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

-- Roblox's default R15 body (blocky), with hair, at a share `s` of its size.
local BODY = {
	LowerTorso = { size = { 2, 0.4, 1 }, att = { WaistRigAttachment = { 0, 0.2, 0 }, LeftHipRigAttachment = { -0.5, -0.2, 0 }, RightHipRigAttachment = { 0.5, -0.2, 0 } } },
	UpperTorso = { size = { 2, 1.6, 1 }, att = { WaistRigAttachment = { 0, -0.8, 0 }, NeckRigAttachment = { 0, 0.8, 0 }, LeftShoulderRigAttachment = { -1, 0.56, 0 }, RightShoulderRigAttachment = { 1, 0.56, 0 } } },
	Head = { size = { 1.2, 1.2, 1.2 }, att = { NeckRigAttachment = { 0, -0.6, 0 }, HairAttachment = { 0, 0.6, 0 } } },
	LeftUpperArm = { size = { 1, 1.17, 1 }, att = { LeftShoulderRigAttachment = { 0.5, 0.4, 0 }, LeftElbowRigAttachment = { 0, -0.39, 0 } } },
	LeftLowerArm = { size = { 1, 1.05, 1 }, att = { LeftElbowRigAttachment = { 0, 0.18, 0 }, LeftWristRigAttachment = { 0, -0.53, 0 } } },
	LeftHand = { size = { 1, 0.3, 1 }, att = { LeftWristRigAttachment = { 0, 0.13, 0 }, LeftGripAttachment = { 0, -0.15, 0 } } },
	LeftUpperLeg = { size = { 1, 1.22, 1 }, att = { LeftHipRigAttachment = { 0, 0.42, 0 }, LeftKneeRigAttachment = { 0, -0.41, 0 } } },
	LeftLowerLeg = { size = { 1, 1.19, 1 }, att = { LeftKneeRigAttachment = { 0, 0.2, 0 }, LeftAnkleRigAttachment = { 0, -0.55, 0 } } },
	LeftFoot = { size = { 1, 0.3, 1 }, att = { LeftAnkleRigAttachment = { 0, 0.1, 0 } } },
}
-- And a slim one, as most avatars with a person's proportions are: long legs, narrow chest, small head, thin arms.
local SLIM = {
	LowerTorso = { size = { 1.25, 0.5, 0.8 }, att = { WaistRigAttachment = { 0, 0.25, 0 }, LeftHipRigAttachment = { -0.33, -0.15, 0 }, RightHipRigAttachment = { 0.33, -0.15, 0 } } },
	UpperTorso = { size = { 1.45, 1.4, 0.85 }, att = { WaistRigAttachment = { 0, -0.7, 0 }, NeckRigAttachment = { 0, 0.7, 0 }, LeftShoulderRigAttachment = { -0.65, 0.45, 0 }, RightShoulderRigAttachment = { 0.65, 0.45, 0 } } },
	Head = { size = { 0.8, 0.85, 0.8 }, att = { NeckRigAttachment = { 0, -0.45, 0 }, HairAttachment = { 0, 0.43, 0 } } },
	LeftUpperArm = { size = { 0.5, 1.2, 0.5 }, att = { LeftShoulderRigAttachment = { 0.15, 0.45, 0 }, LeftElbowRigAttachment = { 0, -0.45, 0 } } },
	LeftLowerArm = { size = { 0.45, 1.1, 0.45 }, att = { LeftElbowRigAttachment = { 0, 0.4, 0 }, LeftWristRigAttachment = { 0, -0.5, 0 } } },
	LeftHand = { size = { 0.4, 0.45, 0.5 }, att = { LeftWristRigAttachment = { 0, 0.18, 0 }, LeftGripAttachment = { 0, -0.15, 0 } } },
	LeftUpperLeg = { size = { 0.65, 1.55, 0.7 }, att = { LeftHipRigAttachment = { 0, 0.6, 0 }, LeftKneeRigAttachment = { 0, -0.6, 0 } } },
	LeftLowerLeg = { size = { 0.55, 1.5, 0.6 }, att = { LeftKneeRigAttachment = { 0, 0.5, 0 }, LeftAnkleRigAttachment = { 0, -0.65, 0 } } },
	LeftFoot = { size = { 0.5, 0.35, 1 }, att = { LeftAnkleRigAttachment = { 0, 0.12, 0.2 } } },
}
for _, BODY in { BODY, SLIM } do
	for name, p in table.clone(BODY) do
		if name:sub(1, 4) == "Left" then
			local att = {}
			for a, at in p.att do
				att[a:gsub("^Left", "Right")] = { (a:find("Shoulder") and -at[1] or at[1]), at[2], at[3] }
			end
			BODY[name:gsub("^Left", "Right")] = { size = p.size, att = att }
		end
	end
end

local function rig(s, slim)
	local m = Instance.new("Model")
	for name, p in if slim then SLIM else BODY do
		local part = Instance.new("Part")
		part.Name = name
		part.Size = Vector3.new(p.size[1] * s, p.size[2] * s, p.size[3] * s)
		for a, at in p.att do
			local x = Instance.new("Attachment")
			x.Name = a
			-- (Lune keeps an attachment's Position and CFrame apart: set both.)
			x.Position = Vector3.new(at[1] * s, at[2] * s, at[3] * s)
			x.CFrame = CFrame.new(x.Position)
			x.Parent = part
		end
		part.Parent = m
	end
	local hair = Instance.new("Accessory")
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1.3 * s, 0.5 * s, 1.3 * s)
	local ha = Instance.new("Attachment")
	ha.Name = "HairAttachment"
	ha.Position = Vector3.new(0, -0.1 * s, 0)
	ha.CFrame = CFrame.new(ha.Position)
	ha.Parent = handle
	handle.Parent = hair
	hair.Parent = m
	return m
end

return rig
