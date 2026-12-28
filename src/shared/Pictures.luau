--!strict
-- Uploaded pictures as Roblox can show them. Open Cloud hands back a Decal's id for each picture
-- tools/models/upload.mjs uploads, but a Texture or an ImageLabel needs the id of the image inside
-- the decal. Ids already swapped at build time (tools/models/images.json) work as they are; for the
-- rest the image is the one in Shared.PictureIds, looked up once and kept in the game, and for a
-- picture newer than that list the server looks it up (server/Pictures) and shares it as the
-- Workspace attribute Splash<id> = "rbxassetid://<image>".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PictureIds = require(script.Parent:WaitForChild("PictureIds")) :: { [number]: number }

local Pictures = {}

-- (Asked once: previews (tools/emulate) have no IsClient and ask nothing.)
local onClient = (function(): boolean
	local ok, yes = pcall(function()
		return RunService:IsClient()
	end)
	return ok and yes == true
end)()
Pictures.onClient = onClient

-- On a client: when each id was last asked for (server/Pictures.hurry), so a screen full of the same
-- picture asks once, and a picture still missing later asks again.
local asked: { [number]: number } = {}
local ASK_AGAIN = 20

local function ask(id: number)
	if not onClient then
		return
	end
	local now = os.clock()
	if asked[id] and now - asked[id] < ASK_AGAIN then
		return
	end
	asked[id] = now
	local remotes = ReplicatedStorage:FindFirstChild("Cartopia")
	local remote = remotes and remotes:FindFirstChild("Picture")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer(id)
	end
end

-- While picture `id` is still missing, asks again now and then (one watcher per id, for a while).
local watching: { [number]: boolean } = {}
local WATCH_ASKS = 15
local function watch(id: number)
	if watching[id] or not onClient then
		return
	end
	watching[id] = true
	task.spawn(function()
		for _ = 1, WATCH_ASKS do
			task.wait(ASK_AGAIN + 1)
			if workspace:GetAttribute(`Splash{id}`) ~= nil then
				break
			end
			ask(id)
		end
		watching[id] = nil
	end)
end

-- Whether picture `id` is still being looked up (nothing shows for it yet).
function Pictures.missing(id: number): boolean
	return onClient and PictureIds[id] == nil and workspace:GetAttribute(`Splash{id}`) == nil
end

-- The content string to show for an uploaded picture's id.
function Pictures.content(id: number): string
	return (workspace:GetAttribute(`Splash{id}`) :: string?) or `rbxassetid://{PictureIds[id] or id}`
end

-- Shows picture `id` in inst[prop] (a Texture's Texture, an ImageLabel's Image), and swaps in the
-- image's own id once the server has looked it up.
function Pictures.set(inst: Instance, prop: string, id: number)
	local key = `Splash{id}`
	;(inst :: any)[prop] = Pictures.content(id)
	if PictureIds[id] ~= nil or workspace:GetAttribute(key) ~= nil then
		return
	end
	-- Not in yet: ask the server to hurry it (or try again if its lookup failed), and fill it in the
	-- moment it arrives.
	ask(id)
	watch(id)
	local conn: RBXScriptConnection
	conn = workspace:GetAttributeChangedSignal(key):Connect(function()
		conn:Disconnect()
		;(inst :: any)[prop] = Pictures.content(id)
	end)
	inst.Destroying:Once(function()
		conn:Disconnect()
	end)
end

return Pictures
